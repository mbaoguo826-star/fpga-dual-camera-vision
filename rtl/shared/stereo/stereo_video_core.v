`timescale 1ns/1ps
// Real camera pixels flow both directions. Native ISP/DDR/latency path remains independent.
module stereo_video_core #(parameter ROLE_B=0,W=512,H=300)(
 input I_video_clk,I_ddr_clk,I_net_clk,I_rst_n,I_net_rst_n,I_link,
 input I_source_de,input[11:0]I_source_x,I_source_y,input[23:0]I_source_rgb,input[1:0]I_style,
 input[23:0]I_capture_us,I_native_delay,I_time_us,I_time_gray,input I_capture_valid,input[23:0]I_capture_id,
 input I_frame_blank,I_display_de,input[11:0]I_display_x,I_display_y,input[1:0]I_view,
 output O_tx_start,O_tx_valid,output[7:0]O_tx_data,output[15:0]O_tx_length,input I_tx_ready,I_tx_done,
 input I_rx_valid,I_rx_first,I_rx_last,input[7:0]I_rx_data,input[15:0]I_rx_length,
 output O_local_write,output[24:0]O_local_addr,output[127:0]O_local_data,input I_local_ready,
 output O_remote_write,output[24:0]O_remote_addr,output[127:0]O_remote_data,input I_remote_ready,
 output O_display_read,output[24:0]O_display_addr,input I_display_ready,I_display_valid,input[127:0]I_display_data,
 output[23:0]O_rgb,output O_pixel_valid,output[1:0]O_view,
 output reg[107:0]O_status_a,O_status_b,output reg[23:0]O_local_delay,O_remote_rx_age,
 output reg O_local_latency_valid,O_remote_age_valid,output O_video_fault,O_packet_fault,output O_video_link);
 wire video_reset_n,ddr_reset_n,packet_reset_n;
 stereo_reset_sync reset_video(I_video_clk,I_rst_n,video_reset_n);
 stereo_reset_sync reset_ddr(I_ddr_clk,I_rst_n,ddr_reset_n);
 stereo_reset_sync reset_packet(I_net_clk,I_rst_n&&I_net_rst_n,packet_reset_n);
 (* async_reg="true" *)reg[2:0]link_video,link_ddr;
 (* async_reg="true" *)reg[1:0]local_fresh_v,remote_fresh_v;
 always @(posedge I_video_clk or negedge video_reset_n)if(!video_reset_n)begin local_fresh_v<=0;remote_fresh_v<=0;end else begin local_fresh_v<={local_fresh_v[0],local_fresh};remote_fresh_v<={remote_fresh_v[0],remote_fresh};end
 (* async_reg="true" *)reg[23:0]tg1,tg2;wire[23:0]ddr_time;
 genvar k;generate for(k=0;k<24;k=k+1)begin:g_gray assign ddr_time[k]=^(tg2>>k);end endgenerate
 always @(posedge I_video_clk or negedge video_reset_n)if(!video_reset_n)link_video<=0;else link_video<={link_video[1:0],I_link};
 always @(posedge I_ddr_clk or negedge ddr_reset_n)if(!ddr_reset_n)begin link_ddr<=0;tg1<=0;tg2<=0;end else begin link_ddr<={link_ddr[1:0],I_link};tg1<=I_time_gray;tg2<=tg1;end
 assign O_video_link=link_video[2];
 wire net_drop,local_drop;wire[31:0]net_fid,local_fid;
 stereo_row_sender #(.W(W),.H(H),.STEP(1),.SOURCE(ROLE_B)) network_capture(
 I_video_clk,video_reset_n,link_video[2],I_source_de,I_source_x,I_source_y,I_source_rgb,I_style,I_capture_us,I_native_delay,I_capture_valid,I_capture_id,
 I_net_clk,packet_reset_n,I_tx_ready,I_tx_done,O_tx_start,O_tx_valid,O_tx_data,O_tx_length,net_fid,net_drop);
 wire display_frame;
 wire local_front_valid,remote_front_valid,local_cap_valid,remote_cap_valid,local_seq,remote_seq;
 wire[24:0]local_front,remote_front;wire[31:0]local_front_fid,remote_front_fid;
 wire[23:0]local_cap,remote_cap,local_native,remote_native,local_received,remote_received;
 wire[1:0]local_style,remote_style;wire[7:0]local_bad,remote_bad,local_dropped,remote_dropped;
 assign local_bad=0;assign local_dropped=0;
 stereo_local_writer #(.W(W),.H(H),.BASE(25165824),.STRIDE(262144)) local_store(
 I_video_clk,I_ddr_clk,I_rst_n,I_source_de,I_source_x,I_source_y,I_source_rgb,I_style,I_capture_us,I_capture_valid,I_capture_id,
 display_frame,ddr_time,I_local_ready,O_local_write,O_local_addr,O_local_data,
 local_front_valid,local_front,local_front_fid,local_cap,local_native,local_received,local_style,local_cap_valid,local_drop,local_seq);
 stereo_row_to_ddr #(.W(W),.H(H),.SOURCE(!ROLE_B),.COUNTER_BITS(8),.KEEP_CAPTURE_TIME(0),.BASE(29360128),.STRIDE(262144)) remote_store(
 I_net_clk,I_ddr_clk,I_rst_n,I_rx_valid,I_rx_first,I_rx_last,I_rx_data,I_rx_length,
 display_frame,ddr_time,I_remote_ready,O_remote_write,O_remote_addr,O_remote_data,
 remote_front_valid,remote_front,remote_front_fid,remote_cap,remote_native,remote_received,remote_style,remote_cap_valid,remote_bad,remote_dropped,remote_seq);
 wire[23:0]local_age=ddr_time-local_received,remote_age=ddr_time-remote_received;
 reg local_fresh,remote_fresh;
 always @(posedge I_ddr_clk or negedge ddr_reset_n)
 if(!ddr_reset_n)begin local_fresh<=0;remote_fresh<=0;end
 else begin local_fresh<=local_front_valid&&local_age<500000;remote_fresh<=remote_front_valid&&remote_age<500000&&link_ddr[2];end
 wire underrun;
 stereo_line_reader #(.W(W),.H(H)) reader(
 I_video_clk,I_ddr_clk,I_rst_n,I_frame_blank,I_display_de,I_display_x,I_display_y,I_view,
 ROLE_B?remote_front:local_front,ROLE_B?local_front:remote_front,
 ROLE_B?remote_fresh:local_fresh,ROLE_B?local_fresh:remote_fresh,
 display_frame,O_display_read,O_display_addr,I_display_ready,I_display_valid,I_display_data,
 O_rgb,O_pixel_valid,O_view,underrun);
 // Front metadata changes only after this display's vertical-blank request.
 // Capture in the next active raster: it has been stable for >20 blank lines.
 // Integration must constrain this held metadata bus; it is not a free-running CDC bus.
 wire[107:0]local_status={local_fresh_v[1],local_cap_valid,local_style,local_received,local_native,local_cap,local_front_fid};
 wire[107:0]remote_status={remote_fresh_v[1],remote_cap_valid,remote_style,remote_received,remote_native,remote_cap,remote_front_fid};
 wire[23:0]local_elapsed=I_time_us-local_cap,remote_elapsed=I_time_us-remote_received;
 always @(posedge I_video_clk or negedge video_reset_n)begin
 if(!video_reset_n)begin O_status_a<=0;O_status_b<=0;O_local_delay<=0;O_remote_rx_age<=0;O_local_latency_valid<=0;O_remote_age_valid<=0;end
 else begin
 if(I_display_de&&I_display_x==0&&I_display_y==0)begin O_status_a<=ROLE_B?remote_status:local_status;O_status_b<=ROLE_B?local_status:remote_status;end
 if(I_display_de&&I_display_x==0&&I_display_y==((O_view==0||O_view==3)?H/2:0))begin
 O_local_delay<=local_elapsed;O_local_latency_valid<=local_front_valid&&local_cap_valid&&local_elapsed<1000000;
 O_remote_rx_age<=remote_elapsed;O_remote_age_valid<=remote_front_valid&&link_video[2]&&remote_elapsed<500000;
 end
 end end
 assign O_video_fault=local_drop||local_seq||underrun;
 assign O_packet_fault=net_drop||remote_seq||local_bad!=0||remote_bad!=0||local_dropped!=0||remote_dropped!=0;
endmodule
