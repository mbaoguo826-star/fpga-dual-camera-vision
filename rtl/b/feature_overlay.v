`timescale 1ns/1ps
// Two display-clock cycles. Results must be frame-latched by feature_display_control.
// Only primary-camera coordinates may draw over the local image; secondary is text only.
module feature_overlay #(parameter ROLE_B=0)(input I_clk,I_rst_n,I_de,input[11:0]I_x,I_y,
 input[215:0]I_primary,I_secondary,input I_primary_fresh,I_secondary_fresh,I_link,I_alarm,
 input[3:0]I_flags,input[6:0]I_gain,output reg O_hit,output reg[23:0]O_color);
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
 8'd71:glyph=35'b01111100001000010111100011000101111;
 8'd72:glyph=35'b10001100011000111111100011000110001;
 8'd75:glyph=35'b10001100101010011000101001001010001;
 8'd78:glyph=35'b10001110011010110011100011000110001;
 8'd89:glyph=35'b10001100010101000100001000010000100;
 default:glyph=0;endcase end endfunction

 wire[11:0]lx=I_x-624,ly=I_y-16;
 wire[5:0]col=lx/12;wire[1:0]row=ly[5:4];
 wire[215:0]value=I_primary;
 wire fresh=row==0?I_primary_fresh:I_secondary_fresh;
 wire[11:0]cx={1'b0,value[79:72],3'b0},cy={1'b0,value[87:80],3'b0};
 reg[7:0]ch;reg[34:0]shape;
 always @*begin
 ch=32;
 if(row==1)begin
 if(col==0)ch="L";
 else if(col>=1&&col<=8)ch=hexchar(I_primary[167-(col-1)*4-:4]);
 else if(col==10)ch="R";
 else if(col>=11&&col<=18)ch=hexchar(I_primary[135-(col-11)*4-:4]);
 else if(col==20)ch="M";else if(col==21)ch=I_primary[33]?"1":"0";
 else if(col==23)ch="S";else if(col==24)ch=I_primary[34]?"1":"0";
 end else if(row==0)case(col)
 0:ch=(row==0)?(ROLE_B?"B":"A"):(ROLE_B?"A":"B");
 2:ch="V";3:ch=fresh&&value[32]?"1":"0";
 5:ch="C";6:ch=hexchar({2'b0,value[37:36]});
 8:ch="S";9:ch=hexchar({2'b0,value[39:38]});
 11:ch="X";12:ch=hexchar(cx[11:8]);13:ch=hexchar(cx[7:4]);14:ch=hexchar(cx[3:0]);
 16:ch="Y";17:ch=hexchar(cy[11:8]);18:ch=hexchar(cy[7:4]);19:ch=hexchar(cy[3:0]);
 21:ch="H";22:ch="E";23:ch="X";
 endcase
 else if(row==2)case(col)
 0:ch="L";1:ch="I";2:ch="N";3:ch="K";5:ch=I_link?"1":"0";
 7:ch="A";8:ch="U";9:ch="T";10:ch="O";12:ch=I_flags[0]?"1":"0";
 14:ch="G";15:ch=hexchar({1'b0,I_gain[6:4]});16:ch=hexchar(I_gain[3:0]);
 18:ch="A";19:ch="L";21:ch=I_alarm?"1":"0";
 24:ch="S";25:ch=hexchar(I_flags);
 endcase
 else if(row==3)ch=32;
 shape=glyph(ch);
 end
 function edgebox;input[11:0]x,y;input[7:0]x0,y0,x1,y1;
 reg[11:0]left,right,top,bottom;begin
 left={1'b0,x0,3'b0};right={1'b0,x1,3'b111};top={1'b0,y0,3'b0};bottom={1'b0,y1,3'b111};
 edgebox=(x>=left&&x<=right&&y>=top&&y<=bottom)&&
 (x-left<2||right-x<2||y-top<2||bottom-y<2);
 end endfunction
 wire text_area=I_x>=624&&I_x<948&&I_y>=16&&I_y<96;
 wire stroke=(lx%12)<10&&ly[3:1]<7&&shape[34-ly[3:1]*5-(lx%12)/2];
 wire target=I_primary_fresh&&I_flags[1]&&I_primary[32]&&edgebox(I_x,I_y,I_primary[47:40],I_primary[55:48],I_primary[63:56],I_primary[71:64]);
 wire motion=I_primary_fresh&&I_flags[2]&&I_primary[33]&&edgebox(I_x,I_y,I_primary[191:184],I_primary[199:192],I_primary[207:200],I_primary[215:208]);
 wire zh_region,zh_stroke;
 vision_zh_label #(.PIPE(1)) labels(I_clk,I_rst_n,I_de,I_x-12'd624,I_y-12'd64,1'b0,
 I_primary_fresh&&I_flags[1]&&I_primary[32],I_primary[37:36],I_primary[39:38],zh_region,zh_stroke);
 reg hit1;reg zh_alarm1;reg[23:0]color1;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin hit1<=0;zh_alarm1<=0;color1<=0;O_hit<=0;O_color<=0;end
 else begin
 zh_alarm1<=I_alarm;hit1<=I_de&&(text_area||target||motion);
 color1<=text_area?(stroke?(I_alarm?24'hff6060:24'hffffff):24'h102030):(target?24'hffff00:24'hff00ff);
 O_hit<=hit1;O_color<=zh_region?(zh_stroke?(zh_alarm1?24'hff6060:24'hffffff):24'h102030):color1;
 end end
endmodule
