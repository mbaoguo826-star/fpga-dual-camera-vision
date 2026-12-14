`timescale 1ns/1ps
// Independent frame-word counter; observation only, no stream feedback.
module isp_stream_monitor #(parameter FRAME_WORDS=153600, WARMUP_FRAMES=16)(
 input I_clk,I_rst_n,I_frame_start,I_valid,output reg O_bad_count);
 reg [17:0] words;
 reg [4:0] warmup;
 reg seen;
 always @(posedge I_clk or negedge I_rst_n) begin
  if(!I_rst_n) begin words<=0;warmup<=0;seen<=0;O_bad_count<=0;end
  else if(warmup<WARMUP_FRAMES) begin
   words<=0;seen<=0;O_bad_count<=0;
   if(I_frame_start)warmup<=warmup+1'b1;
  end else if(I_frame_start) begin
   if(seen && words!=FRAME_WORDS)O_bad_count<=1;
   seen<=1;words<=I_valid ? 1 : 0;
  end else if(I_valid)words<=words+1'b1;
 end
endmodule
