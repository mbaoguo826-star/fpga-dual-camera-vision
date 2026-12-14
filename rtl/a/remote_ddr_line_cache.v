`timescale 1ns/1ps
// Full512x300 RGB565 remote display, two line banks, one-cycle query response.
// Frame base is snapshotted in DDR domain after writer front-slot swap.
// Pixel coordinates are source coordinates supplied by the display compositor.
module remote_ddr_line_cache #(parameter W=512,H=300,STALE_FRAMES=60,ROTATE180=0)(
 input I_video_clk,I_ddr_clk,I_rst_n,I_frame,I_read,input[15:0]I_x,I_y,
 input I_front_valid,input[24:0]I_front_addr,input[23:0]I_fid,I_capture_us,I_publish_token,input[1:0]I_style,input I_cap_valid,
 output reg O_display_frame,output O_ddr_read,output[24:0]O_ddr_addr,input I_ddr_ready,I_ddr_valid,input[127:0]I_ddr_data,
 output reg O_read_valid,output[15:0]O_pixel,output reg O_front_valid,output reg[23:0]O_fid,O_capture_us,output reg[1:0]O_style,output reg O_cap_valid,
 output reg[31:0]O_age_frames,output O_stale,output O_busy,output reg O_underrun);
 localparam WORDS=W/8,WA=$clog2(WORDS),YA=$clog2(H);
 wire vr,dr;stereo_reset_sync vreset(I_video_clk,I_rst_n,vr),dreset(I_ddr_clk,I_rst_n,dr);
 reg req,ack;reg command_frame;reg[YA-1:0]command_y;reg[7:0]epoch,command_epoch;
 (* async_reg="true" *)reg[1:0]acks,reqs;
 reg[1:0]published,p1,p2,seen,tag_valid;reg[7+YA:0]tag0,tag1,vtag0,vtag1;
 reg[YA-1:0]last_prefetched;reg prefetch_issued;
 reg[24:0]base;reg[YA-1:0]target;reg[7:0]target_epoch;reg[2:0]state;reg[WA:0]issued,returned;
 reg held_valid,held_capvalid;reg[23:0]held_fid,held_capture,held_token;reg[1:0]held_style;
 reg[23:0]seen_token;reg[2:0]lane;
 wire[WA:0]wa={target[0],returned[WA-1:0]},ra={I_y[0],I_x[WA+2:3]};
 wire[127:0]word;wire write_line=I_ddr_valid&&state==4&&returned<WORDS;
 stereo_ram_dp #(.DW(128),.AW(WA+1)) line_ram(I_ddr_clk,I_video_clk,write_line,wa,ra,I_ddr_data,word);
 assign O_pixel=word>>(lane*16);
 assign O_busy=req!=acks[1];assign O_stale=O_front_valid&&O_age_frames>=STALE_FRAMES;
 wire matching=tag_valid[I_y[0]]&&((I_y[0]?vtag1:vtag0)=={epoch,I_y[YA-1:0]});
 wire line_start=I_read&&I_x==0;
 wire[YA-1:0]next_y=I_y+1'b1;
 always @(posedge I_video_clk or negedge vr)begin
 if(!vr)begin
 req<=0;command_frame<=0;command_y<=0;command_epoch<=0;epoch<=0;acks<=0;p1<=0;p2<=0;seen<=0;tag_valid<=0;vtag0<=0;vtag1<=0;last_prefetched<=0;prefetch_issued<=0;
 O_read_valid<=0;lane<=0;O_front_valid<=0;O_fid<=0;O_capture_us<=0;O_style<=0;O_cap_valid<=0;O_age_frames<=0;seen_token<=0;O_underrun<=0;
 end else begin
 acks<={acks[0],ack};p1<=published;p2<=p1;
 if(p2[0]!=seen[0])begin
 vtag0<=tag0;tag_valid[0]<=1;seen[0]<=p2[0];
 if(tag0=={epoch,{YA{1'b0}}})begin
 O_front_valid<=held_valid;O_fid<=held_fid;O_capture_us<=held_capture;O_style<=held_style;O_cap_valid<=held_capvalid;
 if(held_valid&&(!O_front_valid||held_token!=seen_token))O_age_frames<=0;seen_token<=held_token;
 end
 end
 if(p2[1]!=seen[1])begin vtag1<=tag1;tag_valid[1]<=1;seen[1]<=p2[1];end
 lane<=ROTATE180 ? (3'd7-I_x[2:0]) : I_x[2:0];O_read_valid<=I_read&&O_front_valid&&matching&&I_x<W&&I_y<H;
 if(I_frame)begin
 epoch<=epoch+1'b1;tag_valid<=0;prefetch_issued<=0;
 if(O_front_valid&&O_age_frames!=32'hffffffff)O_age_frames<=O_age_frames+1'b1;
 if(!O_busy)begin command_frame<=1;command_y<=0;command_epoch<=epoch+1'b1;req<=~req;end else O_underrun<=1;
 end else if(line_start&&I_y<H-1&&(!prefetch_issued||last_prefetched!=next_y))begin
 if(!O_busy)begin command_frame<=0;command_y<=next_y;command_epoch<=epoch;last_prefetched<=next_y;prefetch_issued<=1;req<=~req;end else O_underrun<=1;
 end
 if(I_read&&O_front_valid&&!matching)O_underrun<=1;
 end end
 assign O_ddr_read=state==4&&issued<WORDS&&I_ddr_ready;
 wire[YA-1:0] memory_y=ROTATE180 ? (H-1-target) : target;
 wire[WA-1:0] memory_word=ROTATE180 ? (WORDS-1-issued[WA-1:0]) : issued[WA-1:0];
 generate if(W==512)begin:g_aligned
 assign O_ddr_addr={base[24:18],memory_y[8:0],memory_word[5:0],3'b000};
 end else begin:g_generic assign O_ddr_addr=base+memory_y*W+memory_word*8;end endgenerate
 always @(posedge I_ddr_clk or negedge dr)begin
 if(!dr)begin reqs<=0;ack<=0;published<=0;tag0<=0;tag1<=0;state<=0;base<=0;target<=0;target_epoch<=0;issued<=0;returned<=0;O_display_frame<=0;held_valid<=0;held_capvalid<=0;held_fid<=0;held_capture<=0;held_token<=0;held_style<=0;end
 else begin
 reqs<={reqs[0],req};O_display_frame<=0;
 case(state)
 0:if(reqs[1]!=ack)begin target<=command_y;target_epoch<=command_epoch;issued<=0;returned<=0;if(command_frame)begin O_display_frame<=1;state<=1;end else state<=4;end
 1:state<=2;
 2:state<=3;
 3:begin base<=I_front_addr;held_valid<=I_front_valid;held_capvalid<=I_cap_valid;held_fid<=I_fid;held_capture<=I_capture_us;held_token<=I_publish_token;held_style<=I_style;state<=4;end
 4:begin
 if(O_ddr_read)issued<=issued+1'b1;
 if(I_ddr_valid&&returned<WORDS)returned<=returned+1'b1;
 if(issued==WORDS&&returned==WORDS)begin if(target[0])tag1<={target_epoch,target};else tag0<={target_epoch,target};published[target[0]]<=~published[target[0]];ack<=reqs[1];state<=0;end
 end
 endcase
 end end
endmodule
