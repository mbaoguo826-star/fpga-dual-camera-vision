`timescale 1ns/1ps
// Sampled adjacent-frame difference, one aggregate moving region. No semantics.
module vision_motion_detect #(
 parameter X0=32,X1=992,Y0=208,Y1=544,STEP_LOG2=3,
 parameter THRESHOLD=24,MIN_CHANGED=12,MAX_PERCENT=60
)(input I_clk,I_rst_n,I_frame,I_de,input[11:0]I_x,I_y,input[23:0]I_rgb,
 output reg O_update,O_valid,O_scene_change,O_fault,
 output reg[11:0]O_x0,O_y0,O_x1,O_y1,output reg[15:0]O_changed,O_frame_id);
 localparam STEP=1<<STEP_LOG2,N=((X1-X0)>>STEP_LOG2)*((Y1-Y0)>>STEP_LOG2);
 function integer bits;input integer n;integer v;begin bits=1;for(v=n-1;v>1;v=v>>1)bits=bits+1;end endfunction
 (* ram_style="block" *)reg[7:0] previous[0:N-1];
 reg[bits(N)-1:0] address;
 reg[15:0] samples,changed;reg ready,pending,armed;
 reg[7:0] old_gray,new_gray;reg[11:0]px,py,minx,miny,maxx,maxy;
 wire sample=I_de && !I_frame && I_x>=X0 && I_x<X1 && I_y>=Y0 && I_y<Y1 &&
 ((I_x & (STEP-1))==0) && ((I_y & (STEP-1))==0);
 wire[7:0]gray={2'd0,I_rgb[23:18]}+{1'b0,I_rgb[15:9]}+{2'd0,I_rgb[7:2]};
 wire[7:0]difference=old_gray>=new_gray?old_gray-new_gray:new_gray-old_gray;
 // No memory reset: compare only after one complete reference frame exists.
 always @(posedge I_clk)if(sample)begin
 old_gray<=previous[address];previous[address]<=gray;
 end
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin
 address<=0;samples<=0;changed<=0;ready<=0;pending<=0;armed<=0;new_gray<=0;px<=0;py<=0;
 minx<=4095;miny<=4095;maxx<=0;maxy<=0;
 O_update<=0;O_valid<=0;O_scene_change<=0;O_fault<=0;
 O_x0<=0;O_y0<=0;O_x1<=0;O_y1<=0;O_changed<=0;O_frame_id<=0;
 end else begin
 O_update<=0;pending<=sample;
 if(sample)begin
 new_gray<=gray;px<=I_x;py<=I_y;
 if(address==N-1)address<=0;else address<=address+1'b1;
 if(samples!=65535)samples<=samples+1'b1;
 end
 if(pending && ready && difference>=THRESHOLD)begin
 if(changed!=65535)changed<=changed+1'b1;
 if(px<minx)minx<=px;if(py<miny)miny<=py;
 if(px>maxx)maxx<=px;if(py>maxy)maxy<=py;
 end
 if(I_frame)begin
 O_update<=1;O_frame_id<=O_frame_id+1'b1;
 O_valid<=ready && samples==N && !pending && changed>=MIN_CHANGED && changed<=N*MAX_PERCENT/100;
 O_scene_change<=ready && samples==N && changed>N*MAX_PERCENT/100;
 O_x0<=minx;O_y0<=miny;O_x1<=maxx+STEP-1;O_y1<=maxy+STEP-1;O_changed<=changed;
 if(armed && (samples!=N || pending))O_fault<=1;
 armed<=1;
 ready<=armed && samples==N && !pending;address<=0;samples<=0;changed<=0;pending<=0;
 minx<=4095;miny<=4095;maxx<=0;maxy<=0;
 end
 end
 end
endmodule
