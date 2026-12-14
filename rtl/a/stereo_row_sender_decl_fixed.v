`timescale 1ns/1ps
// Frame ID is the validated 24-bit RAW capture marker, zero-extended on wire.
// Duplicate IDs mean repeated acquisition frames; they are intentionally retained.
// Bytes 20..23 are reserved zero; legacy I_native_delay is intentionally not transported.
// OSD-free styled pixels. 1024x600 -> 512x300 RGB565. Video is never backpressured.
// Row banks are owned until the packet consumer acknowledges the complete packet.
module stereo_row_sender_decl_fixed #(parameter W=512,H=300,STEP=1,SOURCE=0)(
 input I_video_clk,I_video_rst_n,I_enable,I_de,input[11:0]I_x,I_y,input[23:0]I_rgb,
 input[1:0]I_style,input[23:0]I_capture_us,I_native_delay,input I_capture_valid,input[23:0]I_capture_id,
 input I_packet_clk,I_packet_rst_n,I_ready,I_done,
 output reg O_start,output O_valid,output[7:0]O_data,output[15:0]O_length,
 output reg[31:0]O_source_fid,output reg O_drop);
 localparam PAYLOAD=32+2*W;
 localparam ROW_AW=$clog2(W);
 reg[1:0]request,ack;reg[91:0]desc0,desc1;
 (* async_reg="true" *)reg[1:0]ack1,ack2,req1,req2;
 reg bad_frame,row_allowed;reg[23:0]capture_us;reg[1:0]style;reg cap_valid;
 wire bank=(I_y>>STEP)&1;wire aligned_x=(I_x&((1<<STEP)-1))==0,aligned_y=(I_y&((1<<STEP)-1))==0;
 wire sample=I_de&&I_x<(W<<STEP)&&I_y<(H<<STEP)&&aligned_x&&aligned_y;
 wire startrow=sample&&I_x==0;
 wire free_bank=request[bank]==ack2[bank];
 wire capture=I_video_rst_n&&sample&&I_enable&&(!bad_frame||(I_x==0&&I_y==0))&&(I_x==0?free_bank:row_allowed);
 wire[15:0]pixel=(I_y==0&&I_x<16)?16'd0:{I_rgb[23:19],I_rgb[15:10],I_rgb[7:3]};
 wire[8:0]row_number=I_y>>STEP;
 wire[31:0]frame_fid=I_y==0?{8'd0,(I_capture_valid?I_capture_id:24'd0)}:O_source_fid;
 wire[91:0]descriptor={frame_fid,row_number,(I_y==0?I_style:style),
 (I_y==0?I_capture_us:capture_us),24'd0,(I_y==0?I_capture_valid:cap_valid)};
 wire[ROW_AW-1:0]write_addr=I_x>>STEP;
 // Declare the complete read bus before its first port/concatenation use.
 reg[1:0]state;reg selected,last_bank;reg[91:0]desc;reg[10:0]index;wire[15:0]word;
 wire[ROW_AW-1:0]read_addr=index<31?0:(index+1-32)>>1;
 stereo_ram_dp #(.DW(16),.AW(ROW_AW+1)) row_ram(I_video_clk,I_packet_clk,capture,{bank,write_addr},{selected,read_addr},pixel,word);
 always @(posedge I_video_clk or negedge I_video_rst_n)begin
 if(!I_video_rst_n)begin request<=0;ack1<=0;ack2<=0;desc0<=0;desc1<=0;O_source_fid<=0;O_drop<=0;bad_frame<=1;row_allowed<=0;capture_us<=0;style<=0;cap_valid<=0;end
 else begin
 ack1<=ack;ack2<=ack1;
 if(!I_enable)begin bad_frame<=1;row_allowed<=0;O_drop<=0;end
 if(I_de&&I_x==0&&I_y==0)begin bad_frame<=!I_enable;end
 if(startrow)begin row_allowed<=I_enable&&free_bank;if(I_enable&&!free_bank)begin bad_frame<=1;O_drop<=1;end end
 if(capture&&I_x==((W-1)<<STEP))begin
 if(I_y==0)begin O_source_fid<=frame_fid;capture_us<=I_capture_us;style<=I_style;cap_valid<=I_capture_valid;end
 if(bank)desc1<=descriptor;else desc0<=descriptor;request[bank]<=~request[bank];
 end
 end end
 wire[1:0]pending=req2^ack;wire chosen=pending==3?!last_bank:pending[1];

 wire[31:0]fid=desc[91:60];wire[15:0]row={7'd0,desc[59:51]};wire[1:0]packet_style=desc[50:49];
 wire[31:0]packet_capture={8'd0,desc[48:25]},packet_delay={8'd0,desc[24:1]};
 reg[7:0]b;
 always @*begin
 b=0;
 case(index)
 0:b=8'h53;1:b=8'h54;2:b=1;3:b=8'h10+SOURCE;
 4:b=fid[31:24];5:b=fid[23:16];6:b=fid[15:8];7:b=fid[7:0];
 8:b=row[15:8];9:b=row[7:0];10:b=W>>8;11:b=W&255;12:b=H>>8;13:b=H&255;
 14:b=1;15:b={6'd0,packet_style};
 16:b=packet_capture[31:24];17:b=packet_capture[23:16];18:b=packet_capture[15:8];19:b=packet_capture[7:0];
 20,21,22,23:b=0;
 28:b={7'd0,desc[0]};
 default:if(index>=32)b=index[0]?word[7:0]:word[15:8];
 endcase
 end
 assign O_length=PAYLOAD;assign O_valid=state==2&&I_ready;assign O_data=b;
 always @(posedge I_packet_clk or negedge I_packet_rst_n)begin
 if(!I_packet_rst_n)begin req1<=0;req2<=0;ack<=0;state<=0;selected<=0;last_bank<=1;desc<=0;index<=0;O_start<=0;end
 else begin
 req1<=request;req2<=req1;O_start<=0;
 case(state)
 0:if(pending!=0)begin selected<=chosen;last_bank<=chosen;desc<=chosen?desc1:desc0;index<=0;state<=1;end
 1:begin O_start<=1;state<=2;end
 2:if(I_ready)begin if(index==PAYLOAD-1)state<=3;else index<=index+1'b1;end
 3:if(I_done)begin ack[selected]<=req2[selected];state<=0;end
 endcase
 end end
endmodule
