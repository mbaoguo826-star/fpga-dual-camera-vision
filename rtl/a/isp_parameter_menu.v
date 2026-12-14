`timescale 1ns/1ps
// K3 selects an item; K4 advances its value. Frame latching is downstream.
module isp_parameter_menu #(
 parameter CLK_HZ=52002000,TICK_HZ=1000,DEBOUNCE_SAMPLES=20,HOLD_MS=1000,
 parameter [17:0] DEFAULT_LEVELS=18'h151fa,
 parameter [8:0] MULTILEVEL_MASK=9'h10f
)(input I_clk,I_rst_n,input [1:0] I_buttons,
 output reg [17:0] O_levels,output reg [3:0] O_selected,output [7:0] O_config);
 function integer bits;input integer n;integer v;begin bits=1;for(v=n-1;v>1;v=v>>1)bits=bits+1;end endfunction
 localparam DIV=CLK_HZ/TICK_HZ;
 reg [bits(DIV)-1:0] tick_count;
 wire sample=tick_count==DIV-1;
 (* async_reg="true" *) reg [1:0] button_d1,button_d2;
 reg [1:0] stable,pressed;reg [bits(DEBOUNCE_SAMPLES)-1:0] debounce[0:1];
 reg [bits(HOLD_MS+1)-1:0] hold_count;integer k;
 genvar c;generate for(c=0;c<8;c=c+1)begin:g_enable
  assign O_config[c]=|O_levels[c*2+:2];
 end endgenerate
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin tick_count<=0;button_d1<=2'b11;button_d2<=2'b11;stable<=2'b11;pressed<=0;debounce[0]<=0;debounce[1]<=0;end
  else begin
   button_d1<=I_buttons;button_d2<=button_d1;pressed<=0;
   if(sample)begin
    tick_count<=0;
    for(k=0;k<2;k=k+1)begin
     if(button_d2[k]==stable[k])debounce[k]<=0;
     else if(debounce[k]==DEBOUNCE_SAMPLES-1)begin stable[k]<=button_d2[k];debounce[k]<=0;pressed[k]<=!button_d2[k];end
     else debounce[k]<=debounce[k]+1'b1;
    end
   end else tick_count<=tick_count+1'b1;
  end
 end
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin O_levels<=DEFAULT_LEVELS;O_selected<=0;hold_count<=0;end
  else begin
   if(sample)begin
    if(stable==0)begin
     if(hold_count<HOLD_MS)hold_count<=hold_count+1'b1;
     if(hold_count==HOLD_MS-1)begin O_levels<=DEFAULT_LEVELS;O_selected<=0;end
    end else hold_count<=0;
   end
   if(stable!=0)begin
    if(pressed[0])O_selected<=O_selected==8 ? 0 : O_selected+1'b1;
    else if(pressed[1])begin
     if(MULTILEVEL_MASK[O_selected])O_levels[O_selected*2+:2]<=O_levels[O_selected*2+:2]+2'd1;
     else O_levels[O_selected*2+:2]<=O_levels[O_selected*2+:2]==0 ? 2'd1 : 2'd0;
    end
   end
  end
 end
endmodule
