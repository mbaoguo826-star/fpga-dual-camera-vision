`timescale 1ns/1ps
// DDR-backed A/B compositor. Frame and line commands use held bundles plus toggle ACK.
// Mode 0: A|B; 1: A full; 2: B full; 3: B|A. Switches latch only in vertical blank.
// Fixed 2-pixel-clock RGB latency; a missed line remains black for its entire duration.
module stereo_line_reader #(parameter W=512,H=300)(
 input I_video_clk,I_ddr_clk,I_rst_n,I_frame_blank,I_de,input[11:0]I_x,I_y,input[1:0]I_mode,
 input[24:0]I_front_a,I_front_b,input I_valid_a,I_valid_b,
 output reg O_display_frame,
 output O_ddr_read,output[24:0]O_ddr_addr,input I_ddr_ready,I_ddr_valid,input[127:0]I_ddr_data,
 output reg[23:0]O_rgb,output reg O_pixel_valid,output reg[1:0]O_mode,output reg O_underrun);
 wire video_reset_n,ddr_reset_n;
 stereo_reset_sync reset_a(I_video_clk,I_rst_n,video_reset_n);
 stereo_reset_sync reset_b(I_ddr_clk,I_rst_n,ddr_reset_n);
 localparam WORDS=W/8,TOP=H/2;
 localparam LINE_AW=$clog2(WORDS*2);
 reg request,ack;reg cmd_frame;reg[11:0]cmd_y;reg[1:0]cmd_mode;reg[7:0]epoch,cmd_epoch;
 (* async_reg="true" *)reg a1,a2,r1,r2;
 reg[19:0]tag0,tag1;reg[1:0]published;
 (* async_reg="true" *)reg[1:0]pub1,pub2;reg[1:0]pub_seen;
 reg[19:0]vtag0,vtag1;reg[1:0]tag_valid;
 wire dual=O_mode==0||O_mode==3;
 wire in_view=I_x<W*2&&(dual?(I_y>=TOP&&I_y<TOP+H):I_y<H*2);
 wire next_needed=dual?(I_y>=TOP&&I_y<TOP+H-1):I_y<H*2-1;
 wire[19:0]wanted_tag={epoch,I_y};
 wire matching=frame_allowed&&tag_valid[I_y[0]]&&(I_y[0]?vtag1:vtag0)==wanted_tag;
 reg line_ok,frame_allowed,frame_started;
 wire pixel_ok=I_x==0?matching:line_ok;
 wire[LINE_AW-1:0]read_address=dual?(I_x>>3):(I_x>>4);
 wire[127:0]pixel_word;reg[2:0]lane_d;reg valid_d;
 wire[15:0]pixel=pixel_word>>(lane_d*16);

 always @(posedge I_video_clk or negedge video_reset_n)begin
 if(!video_reset_n)begin request<=0;cmd_frame<=0;cmd_y<=0;cmd_mode<=0;cmd_epoch<=0;epoch<=0;a1<=0;a2<=0;pub1<=0;pub2<=0;pub_seen<=0;vtag0<=0;vtag1<=0;tag_valid<=0;line_ok<=0;frame_allowed<=0;frame_started<=0;lane_d<=0;valid_d<=0;O_rgb<=0;O_pixel_valid<=0;O_mode<=0;O_underrun<=0;end
 else begin
 a1<=ack;a2<=a1;pub1<=published;pub2<=pub1;
 if(pub2[0]!=pub_seen[0])begin vtag0<=tag0;tag_valid[0]<=1;pub_seen[0]<=pub2[0];end
 if(pub2[1]!=pub_seen[1])begin vtag1<=tag1;tag_valid[1]<=1;pub_seen[1]<=pub2[1];end
 if(I_frame_blank)begin
 epoch<=epoch+1'b1;O_mode<=I_mode;tag_valid<=0;line_ok<=0;frame_allowed<=a2==request;frame_started<=1;
 if(a2==request)begin cmd_frame<=1;cmd_y<=(I_mode==0||I_mode==3)?TOP:0;cmd_mode<=I_mode;cmd_epoch<=epoch+1'b1;request<=~request;end else O_underrun<=1;
 end else if(I_de&&I_x==0&&next_needed)begin
 if(a2==request)begin cmd_frame<=0;cmd_y<=I_y+1'b1;cmd_mode<=O_mode;cmd_epoch<=epoch;request<=~request;end else O_underrun<=1;
 end
 if(I_de&&I_x==0)begin line_ok<=matching;if(frame_started&&in_view&&!matching)O_underrun<=1;end
 lane_d<=dual?I_x[2:0]:I_x[3:1];valid_d<=I_de&&in_view&&pixel_ok;
 O_pixel_valid<=valid_d;O_rgb<=valid_d?{pixel[15:11],pixel[15:13],pixel[10:5],pixel[10:9],pixel[4:0],pixel[4:2]}:24'd0;
 end end
 reg[3:0]state;reg[24:0]base_a,base_b;reg valid_a,valid_b;reg[1:0]mode;
 reg[11:0]target_y,row;reg[7:0]target_epoch;reg[8:0]issued,returned,needed;reg[127:0]write_data;
 wire first_half=issued<WORDS;
 wire select_b=mode==2||(mode==0&&!first_half)||(mode==3&&first_half);
 wire[8:0]source_word=(mode==0||mode==3)&&!first_half?issued-WORDS:issued;
 generate if(W==512)begin:g_aligned
 assign O_ddr_addr={select_b?base_b[24:18]:base_a[24:18],row[8:0],source_word[5:0],3'b000};
 end else begin:g_generic assign O_ddr_addr=(select_b?base_b:base_a)+row*W+source_word*8;end endgenerate
 assign O_ddr_read=state==4&&issued<needed&&I_ddr_ready;
 wire return_b=mode==2||(mode==0&&returned>=WORDS)||(mode==3&&returned<WORDS);
 wire[127:0]returned_data=(return_b?valid_b:valid_a)?I_ddr_data:128'd0;
 wire[LINE_AW-1:0]write_address=returned;
 stereo_ram_dp #(.DW(128),.AW(LINE_AW+1)) line_ram(I_ddr_clk,I_video_clk,I_ddr_valid&&state==4&&returned<needed,
 {target_y[0],write_address},{I_y[0],read_address},returned_data,pixel_word);
 always @(posedge I_ddr_clk or negedge ddr_reset_n)begin
 if(!ddr_reset_n)begin r1<=0;r2<=0;ack<=0;state<=0;base_a<=0;base_b<=0;valid_a<=0;valid_b<=0;mode<=0;target_y<=0;row<=0;target_epoch<=0;issued<=0;returned<=0;needed<=0;O_display_frame<=0;tag0<=0;tag1<=0;published<=0;write_data<=0;end
 else begin
 r1<=request;r2<=r1;O_display_frame<=0;
 case(state)
 0:if(r2!=ack)begin
 target_y<=cmd_y;target_epoch<=cmd_epoch;mode<=cmd_mode;row<=(cmd_mode==0||cmd_mode==3)?cmd_y-TOP:cmd_y>>1;needed<=(cmd_mode==0||cmd_mode==3)?WORDS*2:WORDS;issued<=0;returned<=0;
 if(cmd_frame)begin O_display_frame<=1;state<=1;end else state<=4;
 end
 1:state<=2;
 2:state<=3;
 3:begin base_a<=I_front_a;base_b<=I_front_b;valid_a<=I_valid_a;valid_b<=I_valid_b;state<=4;end
 4:begin
 if(O_ddr_read)issued<=issued+1'b1;
 if(I_ddr_valid&&returned<needed)returned<=returned+1'b1;
 if(issued==needed&&returned==needed)begin
 if(target_y[0])tag1<={target_epoch,target_y};else tag0<={target_epoch,target_y};published[target_y[0]]<=~published[target_y[0]];ack<=r2;state<=0;
 end
 end
 endcase
 end end
endmodule
