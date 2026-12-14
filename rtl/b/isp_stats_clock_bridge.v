`timescale 1ns/1ps
// Statistics-only CDC. Payload and frame/line flags cross in the same FIFO.
// No ready signal or feedback exists on the camera/display path.
module isp_stats_clock_bridge(
 input I_camera_clk,I_worker_clk,I_rst_n,I_tvalid,I_tuser,I_tlast,
 input [95:0] I_tdata,
 output reg O_tvalid,O_tuser,O_tlast,output reg [95:0] O_tdata,
 output O_drop);
 reg [1:0] wr_release,rd_release;
 always @(posedge I_camera_clk or negedge I_rst_n)
  if(!I_rst_n)wr_release<=0;else wr_release<={wr_release[0],1'b1};
 always @(posedge I_worker_clk or negedge I_rst_n)
  if(!I_rst_n)rd_release<=0;else rd_release<={rd_release[0],1'b1};
 wire full,empty,valid;wire [127:0] data;
 wire request=I_tvalid || I_tuser;
 wire write_en=wr_release[1] && request && !full;
 reg [8:0] cooldown;
 wire pop=rd_release[1] && cooldown==0 && !empty;
 // Core costs nine clocks per word. Ten-clock spacing also lets the last
 // pixel commit before a following frame marker publishes its snapshot.
 // A frame marker reserves 270 clocks for 256-bin clearing plus first word.
 always @(posedge I_worker_clk or negedge I_rst_n)begin
  if(!I_rst_n)cooldown<=0;
  else if(!rd_release[1])cooldown<=0;
  else begin
   if(cooldown!=0)cooldown<=cooldown-1'b1;
   else if(pop)cooldown<=9;
   if(valid && data[97])cooldown<=270;
  end
 end
 isp_stats_fifo #(.DATA_WIDTH_W(128),.DATA_WIDTH_R(128),
  .ADDR_WIDTH_W(9),.ADDR_WIDTH_R(9),.AL_FULL_NUM(253),.AL_EMPTY_NUM(2),
  .SHOW_AHEAD_EN(1'b0),.OUTREG_EN("NOREG")) u_stats_cdc_fifo(
  .rst(!I_rst_n),.clkw(I_camera_clk),.clkr(I_worker_clk),
  .we(write_en),.di({29'd0,I_tlast,I_tuser,I_tvalid,I_tdata}),
  .re(pop),.dout(data),.valid(valid),.full_flag(full),.empty_flag(empty),
  .afull(),.aempty(),.wrusedw(),.rdusedw());
 // Register the entire returned beat between the crossing FIFO ERAM and
 // statistics FIFO ERAM. All flags and data advance by the same worker clock.
 // Cooldown stays tied to the FIFO return; every delivered beat is delayed
 // equally, preserving word spacing and frame-clear/publication intervals.
 always @(posedge I_worker_clk) O_tdata<=data[95:0];
 always @(posedge I_worker_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin O_tvalid<=0;O_tuser<=0;O_tlast<=0;end
  else begin O_tvalid<=valid && data[96];O_tuser<=valid && data[97];O_tlast<=valid && data[98];end
 end
 reg [4:0] warmup;
 reg dropped;
 always @(posedge I_camera_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin warmup<=0;dropped<=0;end
  else begin
   if(I_tuser && warmup<16)warmup<=warmup+1'b1;
   if(warmup==16 && request && (!wr_release[1] || full))dropped<=1;
  end
 end
 (* async_reg="true" *) reg drop_d1,drop_d2;
 always @(posedge I_worker_clk or negedge I_rst_n)
  if(!I_rst_n)begin drop_d1<=0;drop_d2<=0;end
  else begin drop_d1<=dropped;drop_d2<=drop_d1;end
 assign O_drop=drop_d2;
endmodule
