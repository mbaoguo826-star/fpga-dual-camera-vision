`timescale 1ns/1ps
// K1 styles the local camera. K2 cycles true dual / A-only / B-only.
// SW1/2: 00 uses K2; 01 forces A; 10 forces B; 11 forces dual.
module stereo_keys #(parameter CLK_HZ=52002000)(input I_clk,I_rst_n,input[1:0]I_keys_n,input[3:0]I_switches_n,
 output reg[1:0]O_style,output[1:0]O_view,output[3:0]O_switches);
 (* async_reg="true" *)reg[1:0]k1,k2;(* async_reg="true" *)reg[3:0]sw1,sw2;
 reg[1:0]stable,view;reg[19:0]count0,count1;localparam LIMIT=CLK_HZ/50-1;
 wire[1:0]override_view=~sw2[1:0];
 assign O_view=override_view==0?view:override_view==3?2'd0:override_view;
 assign O_switches=~sw2;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin k1<=3;k2<=3;sw1<=15;sw2<=15;stable<=3;view<=0;O_style<=0;count0<=0;count1<=0;end
 else begin
 k1<=I_keys_n;k2<=k1;sw1<=I_switches_n;sw2<=sw1;
 if(k2[0]==stable[0])count0<=0;else if(count0==LIMIT)begin count0<=0;stable[0]<=k2[0];if(!k2[0])O_style<=O_style+1'b1;end else count0<=count0+1'b1;
 if(k2[1]==stable[1])count1<=0;else if(count1==LIMIT)begin count1<=0;stable[1]<=k2[1];if(!k2[1])view<=view==2?0:view+1'b1;end else count1<=count1+1'b1;
 end end
endmodule
