`timescale 1ns/1ps
module stereo_reset_sync(input I_clk,I_async_rst_n,output O_rst_n);
 (* async_reg="true" *)reg[1:0]release_pipe;
 always @(posedge I_clk or negedge I_async_rst_n)if(!I_async_rst_n)release_pipe<=0;else release_pipe<={release_pipe[0],1'b1};
 assign O_rst_n=release_pipe[1];
endmodule
