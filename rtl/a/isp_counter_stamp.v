`timescale 1ns/1ps
// Pre-rendered original v1019 counter glyphs and scaling. One block RAM read.
// This one-clock result replaces the existing LEVEL_CONTROL colour-register slot.
module isp_counter_stamp #(parameter ROM_FILE="assets/counter_stamp.hex")(
 input I_clk,I_rst_n,I_de,input[11:0]I_x,I_y,input[23:0]I_digits,output O_hit);
 wire[11:0]dx=I_x-12'd375,dy=I_y-12'd120;
 reg[13:0]address;reg zone;reg[3:0]digit,col;reg pixel,valid;
 (* ram_style="bram" *)reg bitmap[0:16383];initial $readmemh(ROM_FILE,bitmap);
 always @*begin
  address=0;zone=0;digit=0;col=0;
  if(I_de && I_x>=375 && I_x<575 && I_y>=120 && I_y<144)begin
   if(dx<108)begin address={2'd0,dy[4:0],dx[6:0]};zone=1;end
   else if(dx>=110)begin
    if(dx<125)begin digit=I_digits[23:20];col=dx-110;end
    else if(dx<140)begin digit=I_digits[19:16];col=dx-125;end
    else if(dx<155)begin digit=I_digits[15:12];col=dx-140;end
    else if(dx<170)begin digit=I_digits[11:8];col=dx-155;end
    else if(dx<185)begin digit=I_digits[7:4];col=dx-170;end
    else begin digit=I_digits[3:0];col=dx-185;end
    address=14'd4096+{1'b0,digit,dy[4:0],col};zone=digit<10;
   end
  end
 end
 always @(posedge I_clk)pixel<=bitmap[address];
 always @(posedge I_clk or negedge I_rst_n)if(!I_rst_n)valid<=0;else valid<=zone;
 assign O_hit=valid && pixel;
endmodule

