`timescale 1ns/1ps
// Two owned frame slots in segmented native ERAM. Pending and front slots are
// never overwritten. Switch only at I_display_frame in vertical blank. Common
// reset asserts in both domains; release is independently synchronized.
module stereo_preview_cache #(parameter W=128,H=75,STALE_FRAMES=60)(
 input I_write_clk,I_display_clk,I_rst_n,I_start,I_pixel_valid,I_commit,
 input[15:0]I_x,I_y,I_pixel,input[23:0]I_fid,I_capture_us,input[1:0]I_style,input I_capture_valid,
 input I_display_frame,I_read,input[15:0]I_read_x,I_read_y,
 output reg O_read_valid,output[15:0]O_pixel,
 output reg O_front_valid,output reg[23:0]O_fid,O_capture_us,output reg[1:0]O_style,output reg O_capture_valid,
 output reg[31:0]O_age_frames,output O_stale,output O_busy,
 output reg[31:0]O_skipped,O_bad_frames);
 localparam N=W*H,SEGS=(N+1023)/1024,AB=($clog2(N)>10?$clog2(N):10),CB=$clog2(N+1);
 wire wr_rst,rd_rst;
 stereo_reset_sync wr_reset(I_write_clk,I_rst_n,wr_rst),rd_reset(I_display_clk,I_rst_n,rd_rst);
 reg request,ack,wbank,front_bank,writing,bad_frame;
 reg[CB-1:0]count;reg[51:0]held;
 (* async_reg="true" *)reg[1:0]ack_sync,request_sync;
 assign O_busy=request!=ack_sync[1];
 wire pending=request_sync[1]!=ack;
 wire[AB-1:0]waddr=I_y*W+I_x,raddr=I_read_y*W+I_read_x;
 wire pixel_ok=I_x<W&&I_y<H&&waddr==count&&count<N;
 wire store=I_pixel_valid&&writing&&!bad_frame&&!I_start&&pixel_ok;
 wire complete=count+(store?1'b1:1'b0)==N;
 function[31:0]inc;input[31:0]v;begin inc=&v?v:v+1'b1;end endfunction
 always @(posedge I_write_clk or negedge wr_rst)begin
 if(!wr_rst)begin request<=0;wbank<=1;held<=0;ack_sync<=0;writing<=0;bad_frame<=0;count<=0;O_skipped<=0;O_bad_frames<=0;end
 else begin
 ack_sync<={ack_sync[0],ack};
 if(I_start)begin
 writing<=!O_busy;bad_frame<=0;count<=0;
 if(O_busy)O_skipped<=inc(O_skipped);
 end else begin
 if(I_pixel_valid&&writing)begin
 if(!pixel_ok)bad_frame<=1;
 if(store)count<=count+1'b1;
 end
 if(I_commit&&writing)begin
 writing<=0;
 if(!bad_frame&&(!I_pixel_valid||pixel_ok)&&complete&&!O_busy)begin
 held<={wbank,I_fid,I_capture_us,I_style,I_capture_valid};request<=~request;wbank<=~wbank;
 end else O_bad_frames<=inc(O_bad_frames);
 end
 end
 end end
 wire[15:0]words[0:2*SEGS-1];
 genvar b,s;
 generate for(b=0;b<2;b=b+1)begin:g_slot
 for(s=0;s<SEGS;s=s+1)begin:g_segment
 stereo_ram_dp #(.DW(16),.AW(10)) ram(I_write_clk,I_display_clk,store&&wbank==b&&(waddr>>10)==s,waddr[9:0],raddr[9:0],I_pixel,words[b*SEGS+s]);
 end end endgenerate
 reg[AB-1:0]read_segment;reg read_bank;
 assign O_pixel=words[read_bank*SEGS+read_segment];
 assign O_stale=O_front_valid&&O_age_frames>=STALE_FRAMES;
 always @(posedge I_display_clk or negedge rd_rst)begin
 if(!rd_rst)begin
 ack<=0;request_sync<=0;front_bank<=0;O_front_valid<=0;O_fid<=0;O_capture_us<=0;O_style<=0;O_capture_valid<=0;O_age_frames<=0;O_read_valid<=0;read_segment<=0;read_bank<=0;
 end else begin
 request_sync<={request_sync[0],request};
 read_segment<=raddr>>10;read_bank<=front_bank;
 O_read_valid<=I_read&&O_front_valid&&!I_display_frame&&I_read_x<W&&I_read_y<H;
 if(I_display_frame)begin
 if(pending)begin
 {front_bank,O_fid,O_capture_us,O_style,O_capture_valid}<=held;O_front_valid<=1;O_age_frames<=0;ack<=request_sync[1];
 end else if(O_front_valid)O_age_frames<=inc(O_age_frames);
 end
 end end
endmodule
