`timescale 1ns/1ps
// Controlled single-object classifier. Not a general semantic detector.
// I_frame is an exclusive separator BEFORE pixel (0,0), and commits the preceding frame.
module feature_target #(parameter W=128,H=75,MIN_PIXELS=64)(
 input I_clk,I_rst_n,I_frame,I_de,input[7:0]I_x,I_y,input[23:0]I_rgb,
 output reg O_update,O_valid,O_fault,output reg[1:0]O_color,O_shape,
 output reg[7:0]O_x0,O_y0,O_x1,O_y1,output reg[15:0]O_area,O_frame_id);
 reg[15:0]n,count[0:2];reg[7:0]minx[0:2],miny[0:2],maxx[0:2],maxy[0:2];reg armed;
 wire[8:0]r={1'b0,I_rgb[23:16]},g={1'b0,I_rgb[15:8]},b={1'b0,I_rgb[7:0]};
 wire[2:0]hit={(b>=64&&b>=r+32&&b>=g+32),(g>=64&&g>=r+32&&g>=b+32),(r>=64&&r>=g+32&&r>=b+32)};
 integer k;reg[1:0]sel;reg[8:0]bw,bh;reg[17:0]box_area,total;reg valid;reg[1:0]shape;
 wire[22:0]hits100=count[sel]*7'd100;
 wire[24:0]box88=box_area*7'd88,box70=box_area*7'd70,box85=box_area*7'd85,box40=box_area*7'd40,box65=box_area*7'd65;
 always @*begin
 sel=0;if(count[1]>count[sel])sel=1;if(count[2]>count[sel])sel=2;
 bw={1'b0,maxx[sel]}-{1'b0,minx[sel]}+9'd1;bh={1'b0,maxy[sel]}-{1'b0,miny[sel]}+9'd1;box_area=bw*bh;total=count[0]+count[1]+count[2];shape=0;
 valid=armed&&n==W*H&&count[sel]>=MIN_PIXELS&&bw>=8&&bh>=8&&4*(total-count[sel])<=count[sel];
 if(valid)begin
  if(hits100>=box88)shape=1; // RECT
  else if(hits100>=box70&&hits100<=box85&&bw*4>=bh*3&&bh*4>=bw*3)shape=2; // CIRCLE
  else if(hits100>=box40&&hits100<=box65&&bw<=bh*2&&bh<=bw*2)shape=3; // TRIANGLE
 end
 if(shape==0)valid=0;
 end
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin
  n<=0;armed<=0;O_update<=0;O_valid<=0;O_fault<=0;O_color<=0;O_shape<=0;O_x0<=0;O_y0<=0;O_x1<=0;O_y1<=0;O_area<=0;O_frame_id<=0;
  for(k=0;k<3;k=k+1)begin count[k]<=0;minx[k]<=255;miny[k]<=255;maxx[k]<=0;maxy[k]<=0;end
 end else begin
  O_update<=0;
  if(I_de&&!I_frame)begin
   if(I_x>=W||I_y>=H)O_fault<=1;
   if(n!=65535)n<=n+1'b1;
   for(k=0;k<3;k=k+1)if(hit[k]&&I_x<W&&I_y<H)begin
    if(count[k]!=65535)count[k]<=count[k]+1'b1;
    if(I_x<minx[k])minx[k]<=I_x;if(I_y<miny[k])miny[k]<=I_y;
    if(I_x>maxx[k])maxx[k]<=I_x;if(I_y>maxy[k])maxy[k]<=I_y;
   end
  end
  if(I_frame)begin
   if(I_de)O_fault<=1;
   if(armed)begin
    O_update<=1;O_frame_id<=O_frame_id+1'b1;O_valid<=valid;
    O_color<=valid?sel+1:0;O_shape<=valid?shape:0;O_area<=valid?count[sel]:0;
    O_x0<=valid?minx[sel]:0;O_y0<=valid?miny[sel]:0;O_x1<=valid?maxx[sel]:0;O_y1<=valid?maxy[sel]:0;
    if(n!=W*H)O_fault<=1;
   end
   armed<=1;n<=0;
   for(k=0;k<3;k=k+1)begin count[k]<=0;minx[k]<=255;miny[k]<=255;maxx[k]<=0;maxy[k]<=0;end
  end
 end end
endmodule
