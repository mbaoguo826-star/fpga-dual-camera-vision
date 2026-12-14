`timescale 1ns/1ps
// Automatic DIGITAL tone/gain loop, not sensor exposure. Measures raw input luminance,
// predicts displayed luminance at current gain, changes gain only on complete frame boundary.
module auto_tone #(parameter PIXELS=9600,TARGET_LOW=96,TARGET_HIGH=144)(
 input I_clk,I_rst_n,I_enable,I_frame,I_de,input[23:0]I_rgb,
 output reg O_de,output reg[23:0]O_rgb,output reg[6:0]O_gain_q4,output reg O_fault);
 reg[21:0]sum;localparam COUNT_BITS=$clog2(PIXELS+2);reg[COUNT_BITS-1:0]count;reg armed;wire[7:0]gray={2'b0,I_rgb[23:18]}+{1'b0,I_rgb[15:9]}+{2'b0,I_rgb[7:2]};
 wire[28:0]predicted=sum*O_gain_q4;
 wire[14:0]rr=I_rgb[23:16]*O_gain_q4,gg=I_rgb[15:8]*O_gain_q4,bb=I_rgb[7:0]*O_gain_q4;
 function[7:0]sat;input[14:0]v;begin sat=|v[14:12]?255:v[11:4];end endfunction
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin sum<=0;count<=0;armed<=0;O_de<=0;O_rgb<=0;O_gain_q4<=16;O_fault<=0;end
 else begin
  O_de<=I_de;O_rgb<=I_enable?{sat(rr),sat(gg),sat(bb)}:I_rgb;
  if(!I_enable)O_gain_q4<=16;
  if(I_de&&!I_frame)begin sum<=sum+gray;if(count!={COUNT_BITS{1'b1}})count<=count+1'b1;end
  if(I_frame)begin
   if(armed&&count!=PIXELS)O_fault<=1;
   if(I_de)O_fault<=1;
   if(I_enable&&armed&&count==PIXELS)begin
    if(predicted<TARGET_LOW*PIXELS*16&&O_gain_q4<64)O_gain_q4<=O_gain_q4+1'b1;
    else if(predicted>TARGET_HIGH*PIXELS*16&&O_gain_q4>8)O_gain_q4<=O_gain_q4-1'b1;
   end
   sum<=0;count<=0;armed<=1;
  end
 end end
endmodule
