`timescale 1ns/1ps
// Direct local preview capture. Avoid serializing local pixels into Ethernet headers
// and parsing them again. Only the remote camera uses a packet receiver.
module stereo_local_writer #(parameter W=512,H=300,BASE=25165824,STRIDE=262144)(
 input I_video_clk,I_ddr_clk,I_rst_n,input I_de,input[11:0]I_x,I_y,input[23:0]I_rgb,
 input[1:0]I_style,input[23:0]I_capture_us,input I_capture_valid,input[23:0]I_capture_id,
 input I_display_frame,input[23:0]I_time_us,input I_ddr_ready,
 output O_ddr_write,output[24:0]O_ddr_addr,output[127:0]O_ddr_data,
 output reg O_front_valid,output reg[24:0]O_front_addr,output reg[31:0]O_front_fid,
 output reg[23:0]O_front_capture_us,O_front_native_us,O_front_received_us,
 output reg[1:0]O_front_style,output reg O_front_capture_valid,output reg O_drop,O_sequence_fault);
 wire video_reset_n,ddr_reset_n;
 stereo_reset_sync reset_a(I_video_clk,I_rst_n,video_reset_n);
 stereo_reset_sync reset_b(I_ddr_clk,I_rst_n,ddr_reset_n);
 localparam WORDS=W/8,WORD_AW=$clog2(WORDS);
 reg[1:0]request,ack;reg[91:0]desc0,desc1;
 (* async_reg="true" *)reg[1:0]ack1,ack2,req1,req2;
 reg[23:0]source_fid,frame_capture;reg[1:0]frame_style;reg frame_capvalid,bad_frame,row_allowed;
 reg[127:0]packed_word;
 wire sample=I_de&&I_x<W*2&&I_y<H*2&&!I_x[0]&&!I_y[0];
 wire source_bank=I_y[1],free_bank=request[source_bank]==ack2[source_bank];
 wire capture=video_reset_n&&sample&&(!bad_frame||(I_x==0&&I_y==0))&&(I_x==0?free_bank:row_allowed);
 wire[15:0]pixel=(I_y==0&&I_x<16)?16'd0:{I_rgb[23:19],I_rgb[15:10],I_rgb[7:3]};
 wire[127:0]next_word={pixel,packed_word[127:16]};
 wire store=capture&&I_x[3:1]==7;
 wire[WORD_AW-1:0]write_word=I_x>>4;
 wire[8:0]source_row=I_y>>1;
 wire[91:0]row_descriptor={8'd0,(I_y==0?(I_capture_valid?I_capture_id:24'd0):source_fid),source_row,I_y==0?I_style:frame_style,I_y==0?I_capture_us:frame_capture,24'd0,I_y==0?I_capture_valid:frame_capvalid};
 stereo_ram_dp #(.DW(128),.AW(WORD_AW+1)) row_ram(I_video_clk,I_ddr_clk,store,{source_bank,write_word},{bank,word_index},next_word,read_word);
 always @(posedge I_video_clk or negedge video_reset_n)begin
 if(!video_reset_n)begin request<=0;ack1<=0;ack2<=0;desc0<=0;desc1<=0;source_fid<=0;frame_capture<=0;frame_style<=0;frame_capvalid<=0;bad_frame<=1;row_allowed<=0;packed_word<=0;O_drop<=0;end
 else begin
 ack1<=ack;ack2<=ack1;
 if(I_de&&I_x==0&&I_y==0)begin bad_frame<=0;end
 if(sample&&I_x==0)begin row_allowed<=free_bank;if(!free_bank)begin bad_frame<=1;O_drop<=1;end end
 if(capture)packed_word<=next_word;
 if(capture&&I_x==(W-1)*2)begin
 if(I_y==0)begin source_fid<=I_capture_valid?I_capture_id:24'd0;frame_capture<=I_capture_us;frame_style<=I_style;frame_capvalid<=I_capture_valid;end
 if(source_bank)desc1<=row_descriptor;else desc0<=row_descriptor;request[source_bank]<=~request[source_bank];
 end
 end end
 reg[2:0]state;reg bank,last_drained;reg[91:0]descriptor;
 reg[WORD_AW-1:0]word_index;reg[8:0]expected_row;reg[1:0]write_slot,front_slot,pending_slot;
 reg writing,pending_valid;reg[23:0]writing_fid,pending_fid;reg[23:0]writing_capture,writing_native,pending_capture,pending_native,pending_received;
 reg[1:0]writing_style,pending_style;reg writing_capvalid,pending_capvalid;
 wire[127:0]read_word;
 wire[1:0]pending_rows=req2^ack;wire choose_row=pending_rows==3?!last_drained:pending_rows[1];
 wire[23:0]row_fid=descriptor[83:60];wire[8:0]row_number=descriptor[59:51];
 wire[1:0]available_slot=(front_slot!=0&&(!pending_valid||pending_slot!=0))?0:(front_slot!=1&&(!pending_valid||pending_slot!=1))?1:2;

 assign O_ddr_data=read_word;assign O_ddr_write=state==3&&I_ddr_ready;
 generate if(W==512&&STRIDE==262144&&BASE%1048576==0)begin:g_aligned
 localparam[24:0]REGION=BASE;
 assign O_ddr_addr={REGION[24:20],write_slot,row_number,word_index,3'b000};
 end else begin:g_generic assign O_ddr_addr=BASE+write_slot*STRIDE+row_number*W+word_index*8;end endgenerate
 always @(posedge I_ddr_clk or negedge ddr_reset_n)begin
 if(!ddr_reset_n)begin
 req1<=0;req2<=0;ack<=0;state<=0;bank<=0;last_drained<=1;descriptor<=0;word_index<=0;expected_row<=0;write_slot<=1;front_slot<=0;pending_slot<=0;writing<=0;pending_valid<=0;writing_fid<=0;pending_fid<=0;writing_capture<=0;writing_native<=0;pending_capture<=0;pending_native<=0;pending_received<=0;writing_style<=0;pending_style<=0;writing_capvalid<=0;pending_capvalid<=0;
 O_front_valid<=0;O_front_addr<=BASE;O_front_fid<=0;O_front_capture_us<=0;O_front_native_us<=0;O_front_received_us<=0;O_front_style<=0;O_front_capture_valid<=0;O_sequence_fault<=0;
 end else begin
 req1<=request;req2<=req1;
 if(I_display_frame&&pending_valid)begin
 front_slot<=pending_slot;O_front_addr<=BASE+pending_slot*STRIDE;O_front_valid<=1;O_front_fid<=pending_fid;O_front_capture_us<=pending_capture;O_front_native_us<=pending_native;O_front_received_us<=pending_received;O_front_style<=pending_style;O_front_capture_valid<=pending_capvalid;pending_valid<=0;
 end
 case(state)
 0:if(pending_rows!=0)begin bank<=choose_row;last_drained<=choose_row;descriptor<=choose_row?desc1:desc0;word_index<=0;state<=1;end
 1:begin
 if(row_number==0)begin
 write_slot<=available_slot;writing<=1;writing_fid<=row_fid;writing_capture<=descriptor[48:25];writing_native<=descriptor[24:1];writing_style<=descriptor[50:49];writing_capvalid<=descriptor[0];expected_row<=0;state<=2;
 end else if(writing&&row_fid==writing_fid&&row_number==expected_row&&descriptor[48:25]==writing_capture&&descriptor[24:1]==writing_native&&descriptor[50:49]==writing_style&&descriptor[0]==writing_capvalid)state<=2;
 else begin if(writing)O_sequence_fault<=1;writing<=0;state<=4;end
 end
 2:state<=3;
 3:if(I_ddr_ready)begin
 if(word_index==WORDS-1)begin
 if(row_number==H-1)begin
 pending_slot<=write_slot;pending_fid<=writing_fid;pending_capture<=writing_capture;pending_native<=writing_native;pending_style<=writing_style;pending_capvalid<=writing_capvalid;pending_received<=I_time_us;pending_valid<=1;writing<=0;
 end else expected_row<=row_number+1'b1;
 state<=4;
 end else begin word_index<=word_index+1'b1;state<=2;end
 end
 4:begin ack[bank]<=req2[bank];state<=0;end
 endcase
 end end
endmodule
