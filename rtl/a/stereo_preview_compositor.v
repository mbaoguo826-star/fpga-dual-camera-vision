`timescale 1ns/1ps
// Display-only adapter, 1-cycle pixel/sync latency matching synchronous ERAM.
// MODE0 local, MODE1 bottom-right remote preview, MODE2 remote-only. Modes
// latch in vertical blank. This module neither requests DDR nor stalls video.
module stereo_preview_compositor #(parameter PIP_X=512,PIP_Y=300,PIP_W=512,PIP_H=300,PIP_SHIFT=0,FULL_SHIFT=1)(
 input I_clk,I_rst_n,I_frame,input[1:0]I_mode,
 input I_de,I_hs,I_vs,input[11:0]I_x,I_y,input[23:0]I_local_rgb,
 input I_remote_valid,I_remote_stale,I_remote_read_valid,input[15:0]I_remote_pixel,
 output O_remote_read,output[15:0]O_remote_x,O_remote_y,
 output reg O_de,O_hs,O_vs,output[23:0]O_rgb,output O_waiting);
 reg[1:0]mode,mode_d;reg hit_d;reg[23:0]local_d;
 wire in_pip=I_x>=PIP_X&&I_x<PIP_X+PIP_W&&I_y>=PIP_Y&&I_y<PIP_Y+PIP_H;
 wire available=I_remote_valid&&!I_remote_stale;
 assign O_remote_read=I_de&&available&&(mode==2||(mode==1&&in_pip));
 assign O_remote_x=mode==2?(I_x>>FULL_SHIFT):((I_x-PIP_X)>>PIP_SHIFT);
 assign O_remote_y=mode==2?(I_y>>FULL_SHIFT):((I_y-PIP_Y)>>PIP_SHIFT);
 assign O_waiting=mode!=0&&!available;
 wire[23:0]remote_rgb={I_remote_pixel[15:11],I_remote_pixel[15:13],I_remote_pixel[10:5],I_remote_pixel[10:9],I_remote_pixel[4:0],I_remote_pixel[4:2]};
 assign O_rgb=hit_d&&I_remote_read_valid?remote_rgb:(mode_d==2?24'd0:local_d);
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin mode<=0;mode_d<=0;hit_d<=0;local_d<=0;O_de<=0;O_hs<=0;O_vs<=0;end
 else begin
 if(I_frame)mode<=I_mode;
 mode_d<=mode;hit_d<=O_remote_read;local_d<=I_local_rgb;O_de<=I_de;O_hs<=I_hs;O_vs<=I_vs;
 end end
endmodule
