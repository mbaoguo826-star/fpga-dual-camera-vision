`timescale 1ns/1ps
// Bundled-data request/ack mailbox. Payload held until acknowledged; busy input
// commits are dropped/counted, never overwrite a pending descriptor. Common
// reset must assert in both domains; deassertion is synchronized independently.
module stereo_frame_mailbox #(parameter DW=83)(
 input I_src_clk,I_dst_clk,I_rst_n,I_commit,input[DW-1:0]I_data,
 input I_accept,output O_pending,output[DW-1:0]O_data,output reg O_taken,
 output O_busy,output reg[31:0]O_dropped);
 wire sr,dr;
 stereo_reset_sync rs(I_src_clk,I_rst_n,sr),rd(I_dst_clk,I_rst_n,dr);
 reg request,ack;reg[DW-1:0]held;
 (* async_reg="true" *)reg[1:0]ack_sync,request_sync;
 assign O_busy=request!=ack_sync[1];
 assign O_pending=request_sync[1]!=ack;
 assign O_data=held;
 always @(posedge I_src_clk or negedge sr)begin
 if(!sr)begin request<=0;held<=0;ack_sync<=0;O_dropped<=0;end
 else begin ack_sync<={ack_sync[0],ack};
 if(I_commit)begin
 if(!O_busy)begin held<=I_data;request<=~request;end
 else if(!(&O_dropped))O_dropped<=O_dropped+1'b1;
 end end end
 always @(posedge I_dst_clk or negedge dr)begin
 if(!dr)begin ack<=0;request_sync<=0;O_taken<=0;end
 else begin request_sync<={request_sync[0],request};O_taken<=0;
 if(O_pending&&I_accept)begin ack<=request_sync[1];O_taken<=1;end
 end end
endmodule
