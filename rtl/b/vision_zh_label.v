`timescale 1ns/1ps
// Two-cycle synchronous glyph ROM. Chinese labels are derived only from frame-latched results.
module vision_zh_label #(parameter PIPE=2,parameter FONT="assets/result_zh16.hex")(
 input clk,rst_n,de,input[11:0]x,y,input face_mode,valid,input[1:0]color,shape,
 output wire region,stroke);
 (* ram_style="bram" *)reg[15:0]font_rom[0:511];initial $readmemh(FONT,font_rom);
 reg[4:0]gid;wire[7:0]index=x[11:5];wire ok=valid&&(face_mode||((color!=0)&&(shape!=0)));
 always @*begin gid=0;
 if(!ok)begin
  if(face_mode)case(index)
0:gid=5'd12;
1:gid=5'd13;
2:gid=5'd14;
3:gid=5'd15;
4:gid=5'd18;
5:gid=5'd19;
  endcase
  else case(index)
0:gid=5'd12;
1:gid=5'd13;
2:gid=5'd14;
3:gid=5'd15;
4:gid=5'd16;
5:gid=5'd17;
  endcase
 end else if(face_mode)case(index)
0:gid=5'd18;
1:gid=5'd19;
 endcase
 else begin
 case(index)
0:gid=5'd1;
1:gid=5'd2;
2:gid=5'd0;
 3:case(color)1:gid=5'd3;2:gid=5'd4;3:gid=5'd5;endcase
 4:gid=5'd6;
 5:case(shape)1:gid=5'd7;2:gid=5'd9;3:gid=5'd10;endcase
 6:case(shape)1,2:gid=5'd8;3:gid=5'd11;endcase
 7:if(shape==3)gid=5'd8;
 endcase
 end end
 reg[15:0]row_q;reg[3:0]col_q;reg active_q;
 always @(posedge clk)begin row_q<=font_rom[{gid,y[4:1]}];col_q<=x[4:1];end
 always @(posedge clk or negedge rst_n)begin
 if(!rst_n)active_q<=0;else active_q<=de&&x<324&&y<32;
 end
 generate if(PIPE==1)begin
 assign region=active_q;assign stroke=active_q&&row_q[15-col_q];
 end else begin
 reg r2,s2;always @(posedge clk or negedge rst_n)begin
 if(!rst_n)begin r2<=0;s2<=0;end else begin r2<=active_q;s2<=active_q&&row_q[15-col_q];end
 end
 assign region=r2;assign stroke=s2;
 end endgenerate
endmodule

