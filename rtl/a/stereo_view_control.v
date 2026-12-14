`timescale 1ns/1ps
// K2 uses the existing debounced toggle. 1=PIP A+B,2=B only,0=A only.
// The compositor applies requested changes only at a display frame boundary.
module stereo_view_control(input I_clk,I_rst_n,I_key_toggle,I_remote_valid,
 output reg[1:0]O_selected,output[1:0]O_mode);
 reg key_seen;
 assign O_mode=I_remote_valid?O_selected:2'd0;
 always @(posedge I_clk or negedge I_rst_n)
 if(!I_rst_n)begin key_seen<=0;O_selected<=1;end
 else begin
  key_seen<=I_key_toggle;
  if(I_key_toggle!=key_seen)O_selected<=O_selected==2?0:O_selected+1'b1;
 end
endmodule
