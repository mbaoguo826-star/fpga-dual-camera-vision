`timescale 1ns/1ps
module ext_keys #(parameter CLK_HZ=52000000)(input I_clk,I_rst_n,input [1:0] I_keys_n,
 output reg [1:0] O_mode,output reg O_split);
 (* async_reg="true" *) reg [1:0] key_d1,key_d2;
 reg [1:0] stable;reg [19:0] count0,count1;
 localparam LIMIT=CLK_HZ/50-1;
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin key_d1<=3;key_d2<=3;stable<=3;count0<=0;count1<=0;O_mode<=0;O_split<=0;end
  else begin
   key_d1<=I_keys_n;key_d2<=key_d1;
   if(key_d2[0]==stable[0])count0<=0;
   else if(count0==LIMIT)begin count0<=0;stable[0]<=key_d2[0];if(!key_d2[0])O_mode<=O_mode+1'b1;end
   else count0<=count0+1'b1;
   if(key_d2[1]==stable[1])count1<=0;
   else if(count1==LIMIT)begin count1<=0;stable[1]<=key_d2[1];if(!key_d2[1])O_split<=~O_split;end
   else count1<=count1+1'b1;
  end
 end
endmodule
