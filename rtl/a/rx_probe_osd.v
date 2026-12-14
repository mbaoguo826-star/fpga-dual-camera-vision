`timescale 1ns/1ps
// Frame-stable diagnostics, two rows outside the remote preview window.
module rx_probe_osd(input I_clk,I_rst_n,I_frame,I_de,input[11:0]I_x,I_y,
 input[87:0]I_status,input I_link,I_front,I_stale,input[1:0]I_switch,input[7:0]I_age,
 output reg O_hit,output reg[23:0]O_color);
 reg[87:0]status;reg link,front,stale;reg[1:0]sw;reg[7:0]age;
 always @(posedge I_clk or negedge I_rst_n)
 if(!I_rst_n)begin status<=0;link<=0;front<=0;stale<=0;sw<=0;age<=0;end
 else if(I_frame)begin status<=I_status;link<=I_link;front<=I_front;stale<=I_stale;sw<=I_switch;age<=I_age;end
 function[7:0]hexchar;input[3:0]v;begin hexchar=v<10?48+v:55+v;end endfunction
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
 8'd87:glyph=35'b10001100011000110101101011010101010;
 8'd78:glyph=35'b10001110011010110011100011000110001;
 8'd75:glyph=35'b10001100101010011000101001001010001;
 8'd89:glyph=35'b10001100010101000100001000010000100;
 8'd72:glyph=35'b10001100011000111111100011000110001;
 8'd71:glyph=35'b01110100001000010111100011000101110;
 8'd81:glyph=35'b01110100011000110001101011001001101;
 default:glyph=0;endcase end endfunction

 wire[11:0]lx=I_x-16,ly=I_y-240;wire[5:0]col=lx/12;wire row=ly[4];
 reg[7:0]ch;reg[34:0]shape;
 always @*begin
 ch=32;
 if(!row)case(col)
 0:ch="L";1:ch=link?"1":"0";
 3:ch="G";4,5,6,7,8,9:ch=hexchar(status[64+(9-col)*4+:4]);
 11:ch="B";12,13:ch=hexchar(status[56+(13-col)*4+:4]);
 15:ch="D";16,17:ch=hexchar(status[48+(17-col)*4+:4]);
 19:ch="F";20,21,22,23:ch=hexchar(status[32+(23-col)*4+:4]);
 25:ch="V";26:ch=front?"1":"0";28:ch="S";29:ch=hexchar({2'd0,sw});
 endcase
 else case(col)
 0:ch="E";1,2:ch=hexchar(status[24+(2-col)*4+:4]);
 4:ch="Q";5,6:ch=hexchar(status[16+(6-col)*4+:4]);
 8:ch="K";9,10:ch=hexchar(status[8+(10-col)*4+:4]);
 12:ch="H";13,14:ch=hexchar(status[(14-col)*4+:4]);
 16:ch="T";17,18:ch=hexchar(age[(18-col)*4+:4]);
 20:ch="U";21:ch=stale?"1":"0";
 24:ch="V";25:ch="I";26:ch="E";27:ch="W";29:ch=sw==2?"B":"A";30:ch=sw==1?"B":" ";
 endcase
 shape=glyph(ch);
 end
 wire area=I_x>=16&&I_x<400&&I_y>=240&&I_y<272;
 wire stroke=(lx%12)<10&&ly[3:1]<7&&shape[34-ly[3:1]*5-(lx%12)/2];
 always @(posedge I_clk or negedge I_rst_n)
 if(!I_rst_n)begin O_hit<=0;O_color<=0;end
 else begin O_hit<=I_de&&area;O_color<=stroke?24'hffffff:24'h102030;end
endmodule
