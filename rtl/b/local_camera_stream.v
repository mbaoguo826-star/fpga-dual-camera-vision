`timescale 1ns/1ps
// Local B camera is an independent source. Quantizes only analysis samples, never the displayed video.
module local_camera_stream(input I_clk,I_rst_n,I_de,input[11:0]I_x,I_y,input[23:0]I_rgb,input[3:0]I_flags,
 output reg O_frame,O_de,output reg[7:0]O_x,O_y,output reg[23:0]O_rgb,output reg O_commit,
 output reg[31:0]O_fid,output reg[3:0]O_flags,O_active_flags,output reg O_fault);
 reg armed,primed,pending;reg[15:0]samples;reg[7:0]px,py;reg[23:0]rgb;reg[31:0]frame_id;
 wire first=I_de&&I_x==0&&I_y==0;
 wire sample=I_de&&(armed||first)&&I_x<1024&&I_y<600&&I_x[2:0]==0&&I_y[2:0]==0;
 wire[15:0]q=(I_y==0&&I_x<16)?0:{I_rgb[23:19],I_rgb[15:10],I_rgb[7:3]};
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin armed<=0;primed<=0;pending<=0;samples<=0;px<=0;py<=0;rgb<=0;frame_id<=0;O_frame<=0;O_de<=0;O_x<=0;O_y<=0;O_rgb<=0;O_commit<=0;O_fid<=0;O_flags<=0;O_active_flags<=0;O_fault<=0;end
 else begin
 O_frame<=0;O_commit<=0;O_de<=pending;O_x<=px;O_y<=py;O_rgb<=rgb;pending<=sample;
 if(sample)begin px<=I_x[9:3];py<=I_y[9:3];rgb<={q[15:11],q[15:13],q[10:5],q[10:9],q[4:0],q[4:2]};if(samples!=65535)samples<=samples+1'b1;end
 if(first)begin armed<=1;frame_id<=frame_id+1'b1;samples<=1;O_active_flags<=I_flags;if(!primed)begin O_frame<=1;primed<=1;end end
 if(armed&&I_de&&I_x==1023&&I_y==599)begin O_frame<=1;O_commit<=1;O_fid<=frame_id;O_flags<=O_active_flags;if(samples!=9600)O_fault<=1;end
 end end
endmodule
