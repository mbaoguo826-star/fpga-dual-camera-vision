`timescale 1ns/1ps
// 1-cycle overlay, matching mixer level-control data3 alignment.
module ext_status_osd(input I_clk,I_rst_n,I_frame,I_de,input [11:0] I_x,I_y,
 input [23:0] I_delay_us,I_frame_id,I_max_us,input [15:0] I_repeats,
 input I_valid,input [1:0] I_mode,input I_split,output reg O_hit,output reg [23:0] O_color);
 reg [23:0] delay_bcd,max_bcd,work_bcd,work_max_bcd,bin,bin_max;
 reg [4:0] step;reg busy;
 reg [23:0] id;reg [15:0] repeats;reg valid;reg [1:0] mode;reg split;
 reg [23:0] adjusted,adjusted_max;integer k;
 always @*begin
  adjusted=work_bcd;adjusted_max=work_max_bcd;
  for(k=0;k<6;k=k+1)begin
   if(work_bcd[k*4+:4]>=5)adjusted[k*4+:4]=work_bcd[k*4+:4]+3;
   if(work_max_bcd[k*4+:4]>=5)adjusted_max[k*4+:4]=work_max_bcd[k*4+:4]+3;
  end
 end
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin delay_bcd<=0;max_bcd<=0;work_bcd<=0;work_max_bcd<=0;bin<=0;bin_max<=0;step<=0;busy<=0;
   id<=0;repeats<=0;valid<=0;mode<=0;split<=0;end
  else if(I_frame)begin
   work_bcd<=0;work_max_bcd<=0;bin<=I_delay_us;bin_max<=I_max_us;step<=0;busy<=1;
   id<=I_frame_id;repeats<=I_repeats;valid<=I_valid;mode<=I_mode;split<=I_split;
  end else if(busy)begin
   work_bcd<={adjusted[22:0],bin[23]};work_max_bcd<={adjusted_max[22:0],bin_max[23]};
   bin<={bin[22:0],1'b0};bin_max<={bin_max[22:0],1'b0};step<=step+1'b1;
   if(step==23)begin busy<=0;delay_bcd<={adjusted[22:0],bin[23]};max_bcd<={adjusted_max[22:0],bin_max[23]};end
  end
 end
 function [7:0] hexchar;input [3:0] n;begin hexchar=n<10 ? 8'd48+n : 8'd55+n;end endfunction
 function [34:0] glyph;input [7:0] c;begin case(c)
 8'd48:glyph=35'b01110100011001110101110011000101110;
 8'd49:glyph=35'b00100011000010000100001000010001110;
 8'd50:glyph=35'b01110100010000100010001000100011111;
 8'd51:glyph=35'b11110000010000101110000010000111110;
 8'd52:glyph=35'b00010001100101010010111110001000010;
 8'd53:glyph=35'b11111100001000011110000010000111110;
 8'd54:glyph=35'b01110100001000011110100011000101110;
 8'd55:glyph=35'b11111000010001000100010000100001000;
 8'd56:glyph=35'b01110100011000101110100011000101110;
 8'd57:glyph=35'b01110100011000101111000010000101110;
 8'd65:glyph=35'b01110100011000111111100011000110001;
 8'd66:glyph=35'b11110100011000111110100011000111110;
 8'd67:glyph=35'b01111100001000010000100001000001111;
 8'd68:glyph=35'b11110100011000110001100011000111110;
 8'd69:glyph=35'b11111100001000011110100001000011111;
 8'd70:glyph=35'b11111100001000011110100001000010000;
 8'd73:glyph=35'b01110001000010000100001000010001110;
 8'd76:glyph=35'b10000100001000010000100001000011111;
 8'd77:glyph=35'b10001110111010110101100011000110001;
 8'd79:glyph=35'b01110100011000110001100011000101110;
 8'd80:glyph=35'b11110100011000111110100001000010000;
 8'd82:glyph=35'b11110100011000111110101001001010001;
 8'd83:glyph=35'b01111100001000001110000010000111110;
 8'd84:glyph=35'b11111001000010000100001000010000100;
 8'd85:glyph=35'b10001100011000110001100011000101110;
 8'd86:glyph=35'b10001100011000110001100010101000100;
 8'd88:glyph=35'b10001100010101000100010101000110001;
 default:glyph=0;endcase end endfunction
 wire [11:0] lx=I_x-16,ly=I_y-176;
 wire [5:0] col=lx/12;
 wire [1:0] row=ly[5:4];
 reg [7:0] ch;reg [34:0] shape;
 reg [3:0] digit;
 always @*begin
  ch=32;digit=0;
  case(row)
   0:case(col)
    0:ch="L";1:ch="A";2:ch="T";
    4,5,6,7,8,9:begin digit=delay_bcd[(9-col)*4+:4];ch=valid ? hexchar(digit) : "X";end
    11:ch="U";12:ch="S";14:ch="V";15:ch=valid ? "1" : "0";
   endcase
   1:case(col)
    0:ch="F";1:ch="I";2:ch="D";
    4,5,6,7,8,9:ch=hexchar(id[(9-col)*4+:4]);
    11:ch="R";12:ch="E";13:ch="P";
    15,16,17,18:ch=hexchar(repeats[(18-col)*4+:4]);
   endcase
   2:case(col)
    0:ch="M";1:ch="A";2:ch="X";
    4,5,6,7,8,9:ch=valid ? hexchar(max_bcd[(9-col)*4+:4]) : "X";
    11:ch="U";12:ch="S";
    14:ch="M";15:ch="O";16:ch="D";17:ch="E";19:ch=hexchar({2'b0,mode});
    21:ch="S";22:ch=split ? "1" : "0";
   endcase
  endcase
  shape=glyph(ch);
 end
 wire text_area=I_x>=16 && I_x<304 && I_y>=176 && I_y<224;
 wire stroke=(lx%12)<10 && ly[3:1]<7 && shape[34-ly[3:1]*5-(lx%12)/2];
 wire bar_area=I_x>=16 && I_x<528 && I_y>=228 && I_y<236;
 // One bar pixel = 256 us, saturation at 131.072 ms.
 wire bar_fill=valid && (I_x-16)<(I_delay_us>>8);
 always @(posedge I_clk or negedge I_rst_n)
  if(!I_rst_n)begin O_hit<=0;O_color<=0;end
  else begin
   O_hit<=I_de && (text_area || bar_area);
   if(bar_area)O_color<=bar_fill ? 24'h00c880 : 24'h203040;
   else O_color<=stroke ? (valid ? 24'hffffff : 24'hffb000) : 24'h102030;
  end
endmodule
