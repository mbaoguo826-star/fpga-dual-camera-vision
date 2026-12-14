`timescale 1ns/1ps
// Uses measured local capture->composite-display time, and separately labels remote RX age.
// Snapshots after the image window so the current frame's latency sample is available.
module stereo_status_osd(input I_clk,I_rst_n,I_de,input[11:0]I_x,I_y,
 input[107:0]I_status_a,I_status_b,input[23:0]I_local_delay,I_remote_age,
 input I_local_valid,I_remote_valid,I_link,I_show_bar,input[1:0]I_view,
 output reg O_hit,output reg[23:0]O_color);
 reg[107:0]a,b;reg[15:0]repeat_a,repeat_b;
 reg[23:0]maximum,bcd,bcd_rx,bcd_max,work,bin,adjusted;reg[4:0]step;reg[1:0]phase;reg busy;
 reg lv,rv,link;reg[1:0]view;integer k;
 always @*begin adjusted=work;for(k=0;k<6;k=k+1)if(work[k*4+:4]>=5)adjusted[k*4+:4]=work[k*4+:4]+3;end
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin a<=0;b<=0;repeat_a<=0;repeat_b<=0;maximum<=0;bcd<=0;bcd_rx<=0;bcd_max<=0;work<=0;bin<=0;step<=0;phase<=0;busy<=0;lv<=0;rv<=0;link<=0;view<=0;end
 else if(I_de&&I_x==0&&I_y==450)begin
 if(I_status_a[107]&&I_status_a[106]&&a[107]&&a[106]&&I_status_a[31:0]==a[31:0]&&repeat_a!=65535)repeat_a<=repeat_a+1'b1;
 if(I_status_b[107]&&I_status_b[106]&&b[107]&&b[106]&&I_status_b[31:0]==b[31:0]&&repeat_b!=65535)repeat_b<=repeat_b+1'b1;
 a<=I_status_a;b<=I_status_b;work<=0;bin<=I_local_delay;step<=0;phase<=0;busy<=1;lv<=I_local_valid;rv<=I_remote_valid;link<=I_link;view<=I_view;
 if(I_local_valid&&I_local_delay>maximum)maximum<=I_local_delay;
 end else if(busy)begin
 work<={adjusted[22:0],bin[23]};bin<={bin[22:0],1'b0};step<=step+1'b1;
 if(step==23)begin
 work<=0;step<=0;phase<=phase+1'b1;
 case(phase)
 0:begin bcd<={adjusted[22:0],bin[23]};bin<=I_remote_age;end
 1:begin bcd_rx<={adjusted[22:0],bin[23]};bin<=maximum;end
 2:begin bcd_max<={adjusted[22:0],bin[23]};busy<=0;end
 endcase
 end
 end end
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
 default:glyph=0;endcase end endfunction

 wire[11:0]lx=I_x-624,ly=I_y-464;wire[5:0]col=lx/12;wire[2:0]row=ly[6:4];
 wire[107:0]status=row==0?a:b;reg[7:0]ch;reg[34:0]shape;
 always @*begin
 ch=32;
 if(row<2)case(col)
 0:ch=row==0?"A":"B";2:ch="F";
 3,4,5,6,7,8,9,10:ch=hexchar(status[(10-col)*4+:4]);
 12:ch="M";13:ch=hexchar({2'b0,status[105:104]});15:ch="V";16:ch=(status[107]&&status[106])?"1":"0";
 18:ch="R";19:ch="E";20:ch="P";22,23,24,25:ch=hexchar(row==0?repeat_a[(25-col)*4+:4]:repeat_b[(25-col)*4+:4]);27:ch="H";28:ch="E";29:ch="X";
 endcase
 else if(row==2||row==3)case(col)
 0:ch=row==2?"L":"R";1:ch=row==2?"A":"X";2:ch=row==2?"T":" ";
 4,5,6,7,8,9:ch=(row==2?lv:rv)?hexchar(row==2?bcd[(9-col)*4+:4]:bcd_rx[(9-col)*4+:4]):"X";
 11:ch="U";12:ch="S";14:ch="V";15:ch=(row==2?lv:rv)?"1":"0";
 17:if(row==2)ch="M";18:if(row==2)ch="A";19:if(row==2)ch="X";
 21,22,23,24,25,26:if(row==2)ch=hexchar(bcd_max[(26-col)*4+:4]);28:if(row==2)ch="U";29:if(row==2)ch="S";
 endcase
 else if(row==4)case(col)
 0:ch="V";1:ch="I";2:ch="E";3:ch="W";
 5:ch=view==2?"B":view==3?"B":"A";6:ch=view==0?"B":view==3?"A":" ";
 8:ch="L";9:ch="I";10:ch="N";11:ch="K";13:ch=link?"1":"0";
 endcase
 shape=glyph(ch);
 end
 wire area=I_x>=624&&I_x<984&&I_y>=464&&I_y<544;
 wire stroke=(lx%12)<10&&ly[3:1]<7&&shape[34-ly[3:1]*5-(lx%12)/2];
 wire bar=I_show_bar&&I_x>=752&&I_x<1008&&I_y>=594&&I_y<598;
 always @(posedge I_clk or negedge I_rst_n)
 if(!I_rst_n)begin O_hit<=0;O_color<=0;end
 else begin O_hit<=I_de&&(area||bar);if(bar)O_color<=I_local_valid&&(I_x-752)<(I_local_delay>>9)?24'h00c880:24'h203040;else O_color<=stroke?24'hffffff:24'h102030;end
endmodule
