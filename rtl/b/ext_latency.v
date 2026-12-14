`timescale 1ns/1ps
// FPGA digital latency only: decoded RAW SOF -> recovered video marker.
// Six 24-bit symbols are protected by complement and fixed sentinels.
// First 16 pixels of each frame are reserved (under the original Logo).
module ext_latency #(parameter DISPLAY_HZ=52000000)(
 input I_disp_clk,I_disp_rst_n,I_cam_clk,I_cam_rst_n,
 input I_raw_sof,I_packed_sof,I_packed_valid,input [127:0] I_packed_data,
 output reg [127:0] O_packed_data,
 input I_display_sof,I_display_de,input [23:0] I_display_pixel,
 output reg [23:0] O_delay_us,O_frame_id,output reg O_valid,
 output reg [15:0] O_samples,O_repeats,output reg [23:0] O_max_us,output [23:0] O_capture_us);
 reg [25:0] phase;
 reg [23:0] time_us,time_gray;
 wire [23:0] next_time=time_us+1'b1;
 always @(posedge I_disp_clk or negedge I_disp_rst_n)begin
  if(!I_disp_rst_n)begin phase<=0;time_us<=0;time_gray<=0;end
  else if(phase>=DISPLAY_HZ-1000000)begin
   phase<=phase-(DISPLAY_HZ-1000000);time_us<=next_time;time_gray<=next_time^(next_time>>1);
  end else phase<=phase+1000000;
 end
 (* async_reg="true" *) reg [23:0] gray_d1,gray_d2;
 reg [23:0] capture_us,capture_id;
 reg [1:0] word_index;
 reg [383:0] header;
 wire [23:0] cam_us;
 genvar b;generate for(b=0;b<24;b=b+1)begin:g_gray
  assign cam_us[b]=^(gray_d2>>b);
 end endgenerate
 wire [383:0] new_header={24'hd35a91,capture_us,capture_id,~capture_us,~capture_id,24'h6ca52e,240'd0};
 always @(posedge I_cam_clk or negedge I_cam_rst_n)begin
  if(!I_cam_rst_n)begin gray_d1<=0;gray_d2<=0;capture_us<=0;capture_id<=0;word_index<=3;header<=0;end
  else begin
   gray_d1<=time_gray;gray_d2<=gray_d1;
   if(I_raw_sof)begin capture_us<=cam_us;capture_id<=capture_id+1'b1;end
   if(I_packed_sof)begin
    header<=new_header;word_index<=I_packed_valid ? 1 : 0;
   end else if(I_packed_valid && word_index!=3)word_index<=word_index+1'b1;
  end
 end
 // Combinational replacement preserves every existing valid/frame cycle.
 always @*begin
  O_packed_data=I_packed_data;
  if(I_packed_valid)begin
   if(I_packed_sof)O_packed_data=new_header[383:256];
   else case(word_index)
    0:O_packed_data=header[383:256];
    1:O_packed_data=header[255:128];
    2:O_packed_data=header[127:0];
    default:O_packed_data=I_packed_data;
   endcase
  end
 end
 reg [2:0] state;reg [23:0] received_us,received_id;
 reg [15:0] age_frames;reg seen_in_frame;
 wire [23:0] elapsed=time_us-received_us;
 always @(posedge I_disp_clk or negedge I_disp_rst_n)begin
  if(!I_disp_rst_n)begin state<=0;received_us<=0;received_id<=0;O_delay_us<=0;O_frame_id<=0;
   O_valid<=0;O_samples<=0;O_repeats<=0;O_max_us<=0;age_frames<=0;seen_in_frame<=0;end
  else begin
   if(I_display_sof)begin state<=0;seen_in_frame<=0;
    if(age_frames!=16'hffff)age_frames<=age_frames+1'b1;
    if(age_frames>=4)O_valid<=0;
   end
   if(I_display_de && !seen_in_frame)case(state)
    0:if(I_display_pixel==24'hd35a91)state<=1;
    1:begin received_us<=I_display_pixel;state<=2;end
    2:begin received_id<=I_display_pixel;state<=3;end
    3:state<=I_display_pixel==~received_us ? 4 : 0;
    4:state<=I_display_pixel==~received_id ? 5 : 0;
    5:begin state<=0;
     if(I_display_pixel==24'h6ca52e && elapsed<24'd1000000 &&
        (O_valid || received_id!=O_frame_id))begin
      O_delay_us<=elapsed;O_frame_id<=received_id;O_valid<=1;age_frames<=0;seen_in_frame<=1;
      O_samples<=O_samples+1'b1;
      if(O_valid && O_frame_id==received_id)O_repeats<=O_repeats+1'b1;
      if(!O_valid || elapsed>O_max_us)O_max_us<=elapsed;
     end
    end
    default:state<=0;
   endcase
  end
 end
assign O_capture_us=received_us;
endmodule
