`timescale 1ns/1ps
// Preserve camera write priority and native reader backpressure. Additional clients
// use idle command slots. Ordered tags route ALL read responses to their requester.
module stereo_ddr_arbiter #(parameter TAG_DEPTH=1024,AW=10)(
 input I_clk,I_rst_n,I_memory_ready,
 input I_camera_write,input[24:0]I_camera_addr,input[127:0]I_camera_data,output O_camera_ready,
 input I_native_read,input[24:0]I_native_addr,output O_native_ready,
 input I_local_write,input[24:0]I_local_addr,input[127:0]I_local_data,output O_local_ready,
 input I_remote_write,input[24:0]I_remote_addr,input[127:0]I_remote_data,output O_remote_ready,
 input I_display_read,input[24:0]I_display_addr,output O_display_ready,
 output O_memory_write,O_memory_read,output[24:0]O_memory_addr,output[127:0]O_memory_data,
 input I_return_valid,input[127:0]I_return_data,
 output O_native_valid,output[127:0]O_native_data,output O_display_valid,output[127:0]O_display_data,
 output reg O_fault);
 reg[AW-1:0]wp,rp;reg[AW:0]count;
 wire full=count==TAG_DEPTH,empty=count==0;
 assign O_camera_ready=I_memory_ready;
 assign O_native_ready=I_memory_ready&&!I_camera_write&&!full;
 assign O_local_ready=I_memory_ready&&!I_camera_write&&!I_native_read;
 assign O_remote_ready=O_local_ready&&!I_local_write;
 assign O_display_ready=O_remote_ready&&!I_remote_write&&!full;
 wire wr=I_camera_write||I_local_write||I_remote_write;
 wire rd=I_native_read||I_display_read;
 assign O_memory_write=wr;assign O_memory_read=rd&&!wr;
 assign O_memory_addr=I_camera_write?I_camera_addr:I_native_read?I_native_addr:I_local_write?I_local_addr:I_remote_write?I_remote_addr:I_display_addr;
 assign O_memory_data=I_camera_write?I_camera_data:I_local_write?I_local_data:I_remote_data;
 wire tag_head;wire[AW-1:0]tag_read_addr=rp+(I_return_valid&&!empty);
 stereo_ram_dp #(.DW(1),.AW(AW)) tag_ram(I_clk,I_clk,O_memory_read,wp,tag_read_addr,I_display_read,tag_head);
 wire native=!empty&&!tag_head,display=!empty&&tag_head;
 assign O_native_valid=I_return_valid&&native;assign O_display_valid=I_return_valid&&display;
 assign O_native_data=I_return_data;assign O_display_data=I_return_data;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin wp<=0;rp<=0;count<=0;O_fault<=0;end
 else begin
 if(O_memory_read)begin wp<=wp+1'b1;if(full)O_fault<=1;end
 if(I_return_valid)begin if(empty)O_fault<=1;else rp<=rp+1'b1;end
 case({O_memory_read,I_return_valid&&!empty})2'b10:count<=count+1'b1;2'b01:count<=count-1'b1;default:count<=count;endcase
 if(wr&&rd)O_fault<=1;
 end end
endmodule
