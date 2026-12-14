`timescale 1ns/1ps
// Uniform RGB digital gain; levels0/1 are identity,2 is x2,3 is x3.
// Saturation precedes truncation. Payload and markers always gain one clock.
module isp_rgb_gain(input I_clk,I_rst_n,input [1:0] I_level,
 input I_tvalid,I_tuser,I_tlast,input [95:0] I_tdata,
 output reg O_tvalid,O_tuser,O_tlast,output reg [95:0] O_tdata);
 reg [1:0] active_level;
 wire [1:0] level_used=I_tuser ? I_level : active_level;
 function [7:0] scale;input [7:0] p;input [1:0] level;reg [9:0] v;begin
  case(level)
   2:v={1'b0,p,1'b0};
   3:v={1'b0,p,1'b0}+{2'b0,p};
   default:v={2'b0,p};
  endcase
  scale=|v[9:8] ? 8'd255 : v[7:0];
 end endfunction
 integer k;
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin active_level<=1;O_tvalid<=0;O_tuser<=0;O_tlast<=0;O_tdata<=0;end
  else begin
   if(I_tuser)active_level<=I_level;
   O_tvalid<=I_tvalid;O_tuser<=I_tuser;O_tlast<=I_tlast;
   for(k=0;k<12;k=k+1)O_tdata[k*8+:8]<=scale(I_tdata[k*8+:8],level_used);
  end
 end
endmodule
