`timescale 1ns/1ps
// Analysis side-tap: no video backpressure. Results commit only in vertical blank.
// All boxes/centres refer to A's original 1024x600 image, never to B's camera.
module advanced_local_vision #(parameter ROLE_B=0,ROTATED_DISPLAY=0)(input I_clk,I_rst_n,I_frame,I_de,input[11:0]I_x,I_y,input[23:0]I_rgb,
 input[1:0]I_level,I_view,output[6:0]O_gain,output O_hit,output[23:0]O_color,output O_fault);
 reg[3:0]flags;reg[1:0]view;reg[215:0]result;
 wire[3:0]wanted={(I_level!=0),(I_level>=2),(I_level!=0),(I_level==3)};
 wire frame,de,commit,stream_fault,engine_fault,publish;wire[7:0]x,y;wire[23:0]rgb;wire[31:0]fid;wire[3:0]done_flags,active_flags;wire[215:0]computed;
 local_camera_stream sample(I_clk,I_rst_n,I_de,I_x,I_y,I_rgb,flags,frame,de,x,y,rgb,commit,fid,done_flags,active_flags,stream_fault);
 feature_stream_processor engine(I_clk,I_rst_n,frame,de,x,y,rgb,commit,fid,done_flags,active_flags,publish,computed,engine_fault);
 reg[215:0]latest;
 always @(posedge I_clk or negedge I_rst_n)
 if(!I_rst_n)begin flags<=0;view<=0;result<=0;latest<=0;end else begin
 if(publish)latest<=computed;
 if(I_frame)begin flags<=wanted;view<=I_view;result<=latest;end
 end
 assign O_gain=flags[0]&&result[175]&&!result[35]&&result[174:168]>=8&&result[174:168]<=64 ? result[174:168] : 7'd16;
 wire hit;wire[23:0]color;
 wire[11:0]draw_x=ROTATED_DISPLAY ? (12'd1023-I_x) : I_x,draw_y=ROTATED_DISPLAY ? (12'd599-I_y) : I_y;
 reg[215:0]draw_result;
 reg[8:0]sum_x,sum_y;
 always @*begin
 draw_result=result;sum_x=0;sum_y=0;
 if(ROTATED_DISPLAY)begin
 draw_result[47:40]=8'd127-result[63:56];draw_result[63:56]=8'd127-result[47:40];
 draw_result[55:48]=8'd74-result[71:64];draw_result[71:64]=8'd74-result[55:48];
 sum_x={1'b0,draw_result[47:40]}+draw_result[63:56];sum_y={1'b0,draw_result[55:48]}+draw_result[71:64];
 draw_result[79:72]=sum_x[8:1];draw_result[87:80]=sum_y[8:1];
 draw_result[167:136]=result[135:104];draw_result[135:104]=result[167:136];
 draw_result[191:184]=8'd127-result[207:200];draw_result[207:200]=8'd127-result[191:184];
 draw_result[199:192]=8'd74-result[215:208];draw_result[215:208]=8'd74-result[199:192];
 end
 end

 // Mask local boxes in the remote PIP and remote-only view. Text remains explicitly labelled A.
 wire local_visible=view!=2 && !(view==1&&I_x>=512&&I_y>=176&&I_y<476);
 wire text_visible=draw_x>=624&&draw_x<948&&draw_y>=16&&draw_y<96;
 feature_overlay #(.ROLE_B(ROLE_B)) overlay(I_clk,I_rst_n,I_de&&(local_visible||text_visible),draw_x,draw_y,draw_result,216'd0,
 result[31:0]!=0&&!result[35],1'b0,1'b1,1'b0,flags,O_gain,hit,color);
 assign O_hit=hit&&(flags!=0);assign O_color=color;
 assign O_fault=stream_fault||engine_fault;
endmodule
