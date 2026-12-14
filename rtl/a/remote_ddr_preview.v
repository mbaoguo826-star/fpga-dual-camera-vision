`timescale 1ns/1ps
module remote_ddr_preview #(parameter W=512,H=300,SOURCE=1,STALE_FRAMES=60,ROTATE180=0)(
 input I_packet_clk,I_display_clk,I_ddr_clk,I_rst_n,I_valid,I_first,I_last,input[7:0]I_data,input[15:0]I_length,
 input I_display_frame,I_read,input[15:0]I_read_x,I_read_y,
 output O_read_valid,output[15:0]O_pixel,output O_front_valid,output[23:0]O_fid,O_capture_us,
 output[1:0]O_style,output O_capture_valid,output[31:0]O_age_frames,output O_stale,O_busy,
 output[31:0]O_received_frames,O_bad_packets,O_sequence_errors,O_skipped,O_bad_cache_frames,
 output O_ddr_write,output[24:0]O_ddr_write_addr,output[127:0]O_ddr_write_data,input I_ddr_write_ready,
 output O_ddr_read,output[24:0]O_ddr_read_addr,input I_ddr_read_ready,I_ddr_read_valid,input[127:0]I_ddr_read_data,
 output O_underrun);
 wire pr,dr;stereo_reset_sync p_rst(I_packet_clk,I_rst_n,pr),d_rst(I_ddr_clk,I_rst_n,dr);
 wire ps,pv,commit,capvalid;wire[15:0]px,py,pixel;wire[23:0]fid,cap;wire[1:0]style;wire[31:0]crc;
 // Retain validated packet/frame statistics in their original packet clock domain.
 stereo_rx_frame_stream #(.W(W),.H(H),.SOURCE(SOURCE)) monitor(I_packet_clk,pr,I_valid,I_first,I_last,I_data,I_length,
 ps,pv,px,py,pixel,commit,fid,cap,style,capvalid,crc,O_received_frames,O_bad_packets,O_sequence_errors);
 // This internal receipt token is measured in DDR cycles, never displayed as microseconds.
 reg[23:0]receipt_tick;always @(posedge I_ddr_clk or negedge dr)if(!dr)receipt_tick<=0;else receipt_tick<=receipt_tick+1'b1;
 wire display_frame,front,front_cap,seq;wire[24:0]base;wire[31:0]stored_fid;wire[7:0]app_bad,row_dropped;wire[23:0]stored_cap,unused_native,receipt_token;wire[1:0]stored_style;
 stereo_row_to_ddr_decl_fixed #(.W(W),.H(H),.SOURCE(SOURCE),.COUNTER_BITS(8),.KEEP_CAPTURE_TIME(1),.BASE(29360128),.STRIDE(262144)) store(
 I_packet_clk,I_ddr_clk,I_rst_n,I_valid,I_first,I_last,I_data,I_length,display_frame,receipt_tick,
 I_ddr_write_ready,O_ddr_write,O_ddr_write_addr,O_ddr_write_data,front,base,stored_fid,stored_cap,unused_native,receipt_token,stored_style,front_cap,app_bad,row_dropped,seq);
 assign O_skipped={24'd0,row_dropped};
 remote_ddr_line_cache #(.W(W),.H(H),.STALE_FRAMES(STALE_FRAMES),.ROTATE180(ROTATE180)) display(
 I_display_clk,I_ddr_clk,I_rst_n,I_display_frame,I_read,I_read_x,I_read_y,front,base,stored_fid[23:0],stored_cap,receipt_token,stored_style,front_cap,
 display_frame,O_ddr_read,O_ddr_read_addr,I_ddr_read_ready,I_ddr_read_valid,I_ddr_read_data,O_read_valid,O_pixel,O_front_valid,O_fid,O_capture_us,O_style,O_capture_valid,
 O_age_frames,O_stale,O_busy,O_underrun);
 (* async_reg="true" *)reg[1:0]seq_sync,under_sync;
 always @(posedge I_packet_clk or negedge pr)if(!pr)begin seq_sync<=0;under_sync<=0;end else begin seq_sync<={seq_sync[0],seq};under_sync<={under_sync[0],O_underrun};end
 assign O_bad_cache_frames={31'd0,(seq_sync[1]||under_sync[1])};
endmodule
