`timescale 1ns/1ps
// Single-target temporal association in the input image coordinate system.
module feature_track #(parameter STABLE=3,MAX_JUMP=24,LINE_X=64,HYST=3)(
 input I_clk,I_rst_n,I_update,I_valid,input[1:0]I_color,I_shape,input[7:0]I_x0,I_y0,I_x1,I_y1,
 output reg O_valid,output reg[7:0]O_cx,O_cy,O_x0,O_y0,O_x1,O_y1,
 output reg[1:0]O_color,O_shape,output reg[31:0]O_left,O_right,input I_discontinuity);
 localparam STABLE_BITS=(STABLE<2)?1:$clog2(STABLE+1);reg[STABLE_BITS-1:0]stable;reg[1:0]candidate_color,candidate_shape;reg[7:0]last_x,last_y;reg[1:0]side;
 wire[8:0]sx={1'b0,I_x0}+I_x1,sy={1'b0,I_y0}+I_y1;
 wire[7:0]cx=sx[8:1],cy=sy[8:1];
 wire[7:0]dx=cx>=last_x?cx-last_x:last_x-cx,dy=cy>=last_y?cy-last_y:last_y-cy;
 wire matched=stable!=0&&I_color==candidate_color&&I_shape==candidate_shape&&dx<=MAX_JUMP&&dy<=MAX_JUMP;
 wire accepted=I_valid&&((STABLE==1)||(matched&&stable>=STABLE-1));
 wire[1:0]new_side=cx<LINE_X-HYST?1:cx>LINE_X+HYST?2:0;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin stable<=0;candidate_color<=0;candidate_shape<=0;last_x<=0;last_y<=0;side<=0;O_valid<=0;O_cx<=0;O_cy<=0;O_x0<=0;O_y0<=0;O_x1<=0;O_y1<=0;O_color<=0;O_shape<=0;O_left<=0;O_right<=0;end
 else if(I_discontinuity)begin stable<=0;side<=0;O_valid<=0;O_color<=0;O_shape<=0;end
 else if(I_update)begin
  O_valid<=accepted;
  if(!I_valid)begin stable<=0;side<=0;O_color<=0;O_shape<=0;end
  else begin
   candidate_color<=I_color;candidate_shape<=I_shape;last_x<=cx;last_y<=cy;
   if(!matched)begin stable<=1;side<=0;end else if(stable<STABLE)stable<=stable+1'b1;
   if(accepted)begin
    O_cx<=cx;O_cy<=cy;O_x0<=I_x0;O_y0<=I_y0;O_x1<=I_x1;O_y1<=I_y1;O_color<=I_color;O_shape<=I_shape;
    if(new_side!=0)begin
     if(side==1&&new_side==2&&O_right!=32'hffffffff)O_right<=O_right+1'b1;
     if(side==2&&new_side==1&&O_left!=32'hffffffff)O_left<=O_left+1'b1;
     side<=new_side;
    end
   end
  end
 end end
endmodule
