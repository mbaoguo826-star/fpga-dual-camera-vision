`timescale 1ns/1ps
// Shared processing engine, instantiated separately for A's network image and B's local camera.
module feature_stream_processor(input I_clk,I_rst_n,frame,de,input[7:0]x,y,input[23:0]rgb,
 input commit,input[31:0]fid,input[3:0]flags,active_flags,output reg O_publish,output reg[215:0]O_result,output O_fault);
 wire update,detected,target_fault;wire[1:0]color,shape;wire[7:0]x0,y0,x1,y1;wire[15:0]area,internal_fid;
 feature_target target(I_clk,I_rst_n,frame,de,x,y,rgb,update,detected,target_fault,color,shape,x0,y0,x1,y1,area,internal_fid);
 reg[31:0]previous_fid;reg have_fid,continuous;wire discontinuity=commit&&have_fid&&fid!=previous_fid+1'b1;
 always @(posedge I_clk or negedge I_rst_n)if(!I_rst_n)begin previous_fid<=0;have_fid<=0;continuous<=0;end else if(commit)begin previous_fid<=fid;have_fid<=1;continuous<=!discontinuity;end
 wire tracked;wire[7:0]cx,cy,tx0,ty0,tx1,ty1;wire[1:0]track_color,track_shape;wire[31:0]left_count,right_count;
 feature_track track(I_clk,I_rst_n,update,detected&&flags[1],color,shape,x0,y0,x1,y1,tracked,cx,cy,tx0,ty0,tx1,ty1,track_color,track_shape,left_count,right_count,discontinuity);
 wire moving,scene,motion_fault,motion_update;wire[11:0]mx0,my0,mx1,my1;wire[15:0]changed,mfid;
 vision_motion_detect #(.X0(0),.X1(128),.Y0(0),.Y1(75),.STEP_LOG2(0),.MIN_CHANGED(12)) motion(
 I_clk,I_rst_n,frame,de,{4'd0,x},{4'd0,y},rgb,motion_update,moving,scene,motion_fault,mx0,my0,mx1,my1,changed,mfid);
 wire[6:0]gain;wire tone_fault;wire unused_de;wire[23:0]unused_rgb;
 auto_tone tone(I_clk,I_rst_n,active_flags[0],frame,de,rgb,unused_de,unused_rgb,gain,tone_fault);
 assign O_fault=target_fault||motion_fault||tone_fault;
 reg[2:0]settle;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin settle<=0;O_publish<=0;O_result<=0;end
 else begin
  O_publish<=0;
  if(commit)settle<=3;
  else if(settle!=0)begin
   settle<=settle-1'b1;
   if(settle==1)begin
    O_publish<=1;
    O_result<={my1[7:0],mx1[7:0],my0[7:0],mx0[7:0],5'd0,flags,gain,left_count,right_count,changed,cy,cx,ty1,tx1,ty0,tx0,
     track_shape,track_color,O_fault,scene,moving&&flags[2]&&continuous,tracked,fid};
   end
  end
 end end
endmodule
