`timescale 1ns/1ps
// Fixed 4x decimation in each axis: 512x300 RGB565 -> 128x75 RGB565.
// Every source row is still validated before the preview is publishable.
module stereo_remote_preview #(parameter W=512,H=300,SOURCE=1,STALE_FRAMES=60)(
 input I_packet_clk,I_display_clk,I_rst_n,I_valid,I_first,I_last,input[7:0]I_data,input[15:0]I_length,
 input I_display_frame,I_read,input[15:0]I_read_x,I_read_y,
 output O_read_valid,output[15:0]O_pixel,output O_front_valid,output[23:0]O_fid,O_capture_us,
 output[1:0]O_style,output O_capture_valid,output[31:0]O_age_frames,output O_stale,O_busy,
 output[31:0]O_received_frames,O_bad_packets,O_sequence_errors,O_skipped,O_bad_cache_frames);
 wire start,pixel_valid,commit,capvalid;wire[15:0]x,y,pixel;wire[23:0]fid,cap;wire[1:0]style;wire[31:0]crc;
 wire packet_rst;
 stereo_reset_sync packet_reset(I_packet_clk,I_rst_n,packet_rst);
 stereo_rx_frame_stream #(.W(W),.H(H),.SOURCE(SOURCE)) parser(I_packet_clk,packet_rst,I_valid,I_first,I_last,I_data,I_length,
 start,pixel_valid,x,y,pixel,commit,fid,cap,style,capvalid,crc,O_received_frames,O_bad_packets,O_sequence_errors);
 stereo_preview_cache #(.W(W/4),.H(H/4),.STALE_FRAMES(STALE_FRAMES)) cache(
 I_packet_clk,I_display_clk,I_rst_n,start,pixel_valid&&x[1:0]==0&&y[1:0]==0,commit,
 x>>2,y>>2,pixel,fid,cap,style,capvalid,I_display_frame,I_read,I_read_x,I_read_y,
 O_read_valid,O_pixel,O_front_valid,O_fid,O_capture_us,O_style,O_capture_valid,O_age_frames,O_stale,O_busy,O_skipped,O_bad_cache_frames);
endmodule
