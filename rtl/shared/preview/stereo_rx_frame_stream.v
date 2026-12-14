`timescale 1ns/1ps
// Consumes only CRC-verified application packets. No image RAM or DDR access.
// Pixel outputs are speculative until O_commit. A cache must never publish
// these writes early. O_start restarts a new candidate at validated row zero.
module stereo_rx_frame_stream #(parameter W=512,H=300,SOURCE=1)(
 input I_clk,I_rst_n,I_valid,I_first,I_last,input[7:0]I_data,input[15:0]I_length,
 output reg O_start,O_pixel_valid,output reg[15:0]O_x,O_y,O_pixel,
 output reg O_commit,output reg[23:0]O_fid,O_capture_us,output reg[1:0]O_style,
 output reg O_capture_valid,output reg[31:0]O_pixel_crc,
 output reg[31:0]O_frames,O_bad_packets,O_sequence_errors);
 localparam PAYLOAD=32+2*W;
 reg active,header_ok,row_ok,running;
 reg[15:0]index,row,width,height,expected;
 reg[23:0]fid,capture_us,frame_fid,frame_capture;
 reg[1:0]style,frame_style;reg capture_valid,frame_valid;
 reg[31:0]crc;reg[7:0]pixel_hi;
 function[31:0]next_crc;input[31:0]c;input[7:0]d;integer k;reg[31:0]v;
 begin v=c;for(k=0;k<8;k=k+1)v=(v[0]^d[k])?((v>>1)^32'hedb88320):(v>>1);next_crc=v;end endfunction
 function[31:0]inc;input[31:0]v;begin inc=&v?v:v+1'b1;end endfunction
 wire matching=row==expected&&fid==frame_fid&&capture_us==frame_capture&&style==frame_style&&capture_valid==frame_valid;
 wire final_ok=active&&header_ok&&row_ok&&index==PAYLOAD-1&&I_length==PAYLOAD&&!I_first;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin
 active<=0;header_ok<=0;row_ok<=0;running<=0;index<=0;row<=0;width<=0;height<=0;expected<=0;
 fid<=0;capture_us<=0;frame_fid<=0;frame_capture<=0;style<=0;frame_style<=0;capture_valid<=0;frame_valid<=0;crc<=32'hffffffff;
 O_start<=0;O_pixel_valid<=0;O_x<=0;O_y<=0;O_pixel<=0;pixel_hi<=0;
 O_commit<=0;O_fid<=0;O_capture_us<=0;O_style<=0;O_capture_valid<=0;O_pixel_crc<=0;O_frames<=0;O_bad_packets<=0;O_sequence_errors<=0;
 end else begin
 O_commit<=0;O_start<=0;O_pixel_valid<=0;
 if(I_valid)begin
 if(I_first)begin
  if(active)begin running<=0;O_bad_packets<=inc(O_bad_packets);end
  active<=1;index<=1;header_ok<=I_data==8'h53&&I_length==PAYLOAD;row_ok<=0;
  fid<=0;capture_us<=0;row<=0;width<=0;height<=0;style<=0;capture_valid<=0;
 end else if(active)begin
  if(index!=16'hffff)index<=index+1'b1;else header_ok<=0;
  if(I_length!=PAYLOAD)header_ok<=0;
  case(index)
  1:if(I_data!=8'h54)header_ok<=0;
  2:if(I_data!=1)header_ok<=0;
  3:if(I_data!=8'h10+SOURCE)header_ok<=0;
  4:if(I_data!=0)header_ok<=0;
  5,6,7:fid<={fid[15:0],I_data};
  8:row[15:8]<=I_data;9:row[7:0]<=I_data;
  10:width[15:8]<=I_data;11:width[7:0]<=I_data;
  12:height[15:8]<=I_data;13:height[7:0]<=I_data;
  14:if(I_data!=1)header_ok<=0;
  15:begin style<=I_data[1:0];if(I_data[7:2]!=0)header_ok<=0;end
  16,20,21,22,23,24,25,26,27,29,30:if(I_data!=0)header_ok<=0;
  17,18,19:capture_us<={capture_us[15:0],I_data};
  28:begin capture_valid<=I_data[0];if(I_data[7:1]!=0)header_ok<=0;end
  31:begin
   row_ok<=0;
   if(header_ok&&I_length==PAYLOAD&&I_data==0&&width==W&&height==H&&row<H)begin
    if(row==0)begin
     running<=1;row_ok<=1;expected<=0;crc<=32'hffffffff;O_start<=1;
     frame_fid<=fid;frame_capture<=capture_us;frame_style<=style;frame_valid<=capture_valid;
    end else if(running&&matching)row_ok<=1;
    else begin running<=0;O_sequence_errors<=inc(O_sequence_errors);end
   end else begin header_ok<=0;running<=0;end
  end
  default:if(index>=32&&index<PAYLOAD&&row_ok&&header_ok)begin
   crc<=next_crc(crc,I_data);
   if(!index[0])pixel_hi<=I_data;
   else begin O_pixel_valid<=1;O_x<=(index-32)>>1;O_y<=row;O_pixel<={pixel_hi,I_data};end
  end
  endcase
 end else begin running<=0;end
 if(I_last)begin
  active<=0;row_ok<=0;
  if(final_ok)begin
   if(row==H-1)begin
    O_commit<=1;O_fid<=frame_fid;O_capture_us<=frame_capture;O_style<=frame_style;O_capture_valid<=frame_valid;
    O_pixel_crc<=~next_crc(crc,I_data);O_frames<=inc(O_frames);running<=0;
   end else expected<=row+1'b1;
  end else begin running<=0;O_bad_packets<=inc(O_bad_packets);end
 end
 end
 end end
endmodule
