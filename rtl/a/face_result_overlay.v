module face_result_overlay #(parameter FONT="assets/face_zh16.hex")(
 input clk,rst_n,frame,de,input[11:0]x,y,input visible,
 input done,valid,fault,input[11:0]x0,y0,x1,y1,
 output reg hit,output reg[23:0]color);
 reg pending,pvalid,active;reg[11:0]px0,py0,px1,py1,bx0,by0,bx1,by1;
 reg[3:0]age;reg[1:0]view_mode; // coordinates are local A, never remote B.
 always @(posedge clk)begin
 if(!rst_n)begin pending<=0;pvalid<=0;active<=0;age<=15;px0<=0;py0<=0;px1<=0;py1<=0;bx0<=0;by0<=0;bx1<=0;by1<=0;end
 else begin
 if(frame)begin
  if(pending)begin pending<=0;active<=pvalid;age<=0;bx0<=px0;by0<=py0;bx1<=px1;by1<=py1;end
  else if(age<15)age<=age+1'b1;
 end
 if(done)begin pending<=1;pvalid<=valid&&!fault;px0<=x0;py0<=y0;px1<=x1;py1<=y1;end
 end end
 wire fresh=active&&age<8&&!fault;
 wire box=visible&&fresh&&x>=bx0&&x<=bx1&&y>=by0&&y<=by1&&
 ((x-bx0)<2||(bx1-x)<2||(y-by0)<2||(by1-y)<2);
 wire ta=visible&&x>=624&&x<816&&y>=88&&y<104;
 wire[11:0]lx=x-624;
 reg[2:0]gid;always @*begin
 gid=7;
 if(fresh)case(lx[7:4])0:gid=4;1:gid=5;default:gid=7;endcase
 else if(lx[7:4]<6)gid=lx[6:4];
 end
 (* rom_style="dram" *)reg[15:0]rom[0:127];initial $readmemh(FONT,rom);
 reg[15:0]row;reg[3:0]col;reg text1,box1;
 always @(posedge clk)begin row<=rom[{gid,y[3:0]-4'd8}];col<=lx[3:0];end
 always @(posedge clk)begin
 if(!rst_n)begin text1<=0;box1<=0;hit<=0;color<=0;end
 else begin text1<=de&&ta;box1<=de&&box;hit<=text1||box1;
 color<=box1?24'h00ff40:(row[15-col]?24'hffffff:24'h102030);
 end end
endmodule

