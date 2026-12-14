`timescale 1ns/1ps
// Receives CRC-verified row packets. Two row banks bridge packet clock to DDR.
// Only a complete ordered frame becomes pending; display slot changes at vertical blank.
// DDR addresses are 16-bit-word units, matching the vendor +8 per 128-bit beat convention.
module stereo_row_to_ddr_decl_fixed #(parameter W=512,H=300,SOURCE=0,COUNTER_BITS=32,KEEP_CAPTURE_TIME=1,BASE=28000000,STRIDE=262144)(
 input I_packet_clk,I_ddr_clk,I_rst_n,input I_valid,I_first,I_last,input[7:0]I_data,input[15:0]I_length,
 input I_display_frame,input[23:0]I_time_us,
 input I_ddr_ready,output O_ddr_write,output[24:0]O_ddr_addr,output[127:0]O_ddr_data,
 output reg O_front_valid,output reg[24:0]O_front_addr,output reg[31:0]O_front_fid,
 output reg[23:0]O_front_capture_us,O_front_native_us,O_front_received_us,
 output reg[1:0]O_front_style,output reg O_front_capture_valid,
 output reg[COUNTER_BITS-1:0]O_bad_packets,O_dropped_rows,output reg O_sequence_fault);
 wire packet_reset_n,ddr_reset_n;
 stereo_reset_sync reset_a(I_packet_clk,I_rst_n,packet_reset_n);
 stereo_reset_sync reset_b(I_ddr_clk,I_rst_n,ddr_reset_n);
 localparam WORDS=W/8,PAYLOAD=32+W*2;
 localparam WORD_AW=$clog2(WORDS);
 reg[1:0]request,ack;reg[91:0]desc0,desc1;
 (* async_reg="true" *)reg[1:0]ack1,ack2,req1,req2;
 reg[10:0]index;reg header_ok,packet_owned,allowed,selected,last_bank;reg[23:0]fid;reg[15:0]row,width,height;
 reg[1:0]style;reg[23:0]capture_us,native_us;reg capture_valid;reg[7:0]hi;reg[127:0]packed_word;
 wire[1:0]free_banks=~(request^ack2);wire chosen=free_banks==3?!last_bank:free_banks[1];
 wire store=I_valid&&allowed&&index>=32&&index[3:0]==15;
 wire[127:0]next_word={hi,I_data,packed_word[127:16]};
 wire[WORD_AW-1:0]write_word=(index-32)>>4;
 always @(posedge I_packet_clk or negedge packet_reset_n)begin
 if(!packet_reset_n)begin request<=0;ack1<=0;ack2<=0;desc0<=0;desc1<=0;index<=0;header_ok<=0;packet_owned<=0;allowed<=0;selected<=0;last_bank<=1;fid<=0;row<=0;width<=0;height<=0;style<=0;capture_us<=0;native_us<=0;capture_valid<=0;hi<=0;packed_word<=0;O_bad_packets<=0;O_dropped_rows<=0;end
 else begin
 ack1<=ack;ack2<=ack1;
 if(I_valid)begin
 if(I_first)begin index<=1;header_ok<=I_data==8'h53&&I_length==PAYLOAD;packet_owned<=I_data==8'h53;allowed<=0;fid<=0;capture_us<=0;native_us<=0;end
 else begin
 index<=index+1'b1;
 case(index)
 1:if(I_data!=8'h54)header_ok<=0;2:if(I_data!=1)header_ok<=0;3:if(I_data!=8'h10+SOURCE)header_ok<=0;
 4:if(I_data!=0)header_ok<=0;5,6,7:fid<={fid[15:0],I_data};8:row[15:8]<=I_data;9:row[7:0]<=I_data;
 10:width[15:8]<=I_data;11:width[7:0]<=I_data;12:height[15:8]<=I_data;13:height[7:0]<=I_data;
 14:if(I_data!=1)header_ok<=0;15:begin style<=I_data[1:0];if(I_data[7:2]!=0)header_ok<=0;end
 16,20,21,22,23:if(I_data!=0)header_ok<=0;
 17,18,19:if(KEEP_CAPTURE_TIME)capture_us<={capture_us[15:0],I_data};
 24,25,26,27,29,30:if(I_data!=0)header_ok<=0;
 28:begin capture_valid<=I_data[0];if(I_data[7:1]!=0)header_ok<=0;end
 31:begin
 allowed<=header_ok&&I_data==0&&width==W&&height==H&&row<H&&free_banks!=0;
 selected<=chosen;last_bank<=chosen;packed_word<=0;
 if(header_ok&&width==W&&height==H&&row<H&&free_banks==0&&O_dropped_rows!={COUNTER_BITS{1'b1}})O_dropped_rows<=O_dropped_rows+1'b1;
 end
 default:if(index>=32)begin if(!index[0])hi<=I_data;else packed_word<=next_word;end
 endcase
 end
 if(I_last)begin
 if(allowed&&index==PAYLOAD-1)begin
 if(selected)desc1<={8'd0,fid,row[8:0],style,capture_us,native_us,capture_valid};else desc0<={8'd0,fid,row[8:0],style,capture_us,native_us,capture_valid};
 request[selected]<=~request[selected];
 end else if(packet_owned&&(header_ok==0||index!=PAYLOAD-1))begin if(O_bad_packets!={COUNTER_BITS{1'b1}})O_bad_packets<=O_bad_packets+1'b1;end
 allowed<=0;
 end
 end end end
 reg[2:0]state;reg bank,last_drained;reg[91:0]descriptor;
 reg[WORD_AW-1:0]word_index;reg[8:0]expected_row;reg[1:0]write_slot,front_slot,pending_slot;
 reg writing,pending_valid;reg[23:0]writing_fid,pending_fid;reg[23:0]writing_capture,writing_native,pending_capture,pending_native,pending_received;
 reg[1:0]writing_style,pending_style;reg writing_capvalid,pending_capvalid;
 wire[127:0]read_word;
 wire[1:0]pending_rows=req2^ack;wire choose_row=pending_rows==3?!last_drained:pending_rows[1];
 wire[23:0]row_fid=descriptor[83:60];wire[8:0]row_number=descriptor[59:51];
 wire[1:0]available_slot=(front_slot!=0&&(!pending_valid||pending_slot!=0))?0:(front_slot!=1&&(!pending_valid||pending_slot!=1))?1:2;

 // Full read vectors are declared before RAM instance: verified after TD mapping.
 stereo_ram_dp #(.DW(128),.AW(WORD_AW+1)) row_ram(I_packet_clk,I_ddr_clk,store,{selected,write_word},{bank,word_index},next_word,read_word);
 assign O_ddr_data=read_word;assign O_ddr_write=state==3&&I_ddr_ready;
 generate if(W==512&&STRIDE==262144&&BASE%1048576==0)begin:g_aligned
 localparam[24:0]REGION=BASE;
 assign O_ddr_addr={REGION[24:20],write_slot,row_number,word_index,3'b000};
 end else begin:g_generic assign O_ddr_addr=BASE+write_slot*STRIDE+row_number*W+word_index*8;end endgenerate
 always @(posedge I_ddr_clk or negedge ddr_reset_n)begin
 if(!ddr_reset_n)begin
 req1<=0;req2<=0;ack<=0;state<=0;bank<=0;last_drained<=1;descriptor<=0;word_index<=0;expected_row<=0;write_slot<=1;front_slot<=0;pending_slot<=0;writing<=0;pending_valid<=0;writing_fid<=0;pending_fid<=0;writing_capture<=0;writing_native<=0;pending_capture<=0;pending_native<=0;pending_received<=0;writing_style<=0;pending_style<=0;writing_capvalid<=0;pending_capvalid<=0;
 O_front_valid<=0;O_front_addr<=BASE;O_front_fid<=0;O_front_capture_us<=0;O_front_native_us<=0;O_front_received_us<=0;O_front_style<=0;O_front_capture_valid<=0;O_sequence_fault<=0;
 end else begin
 req1<=request;req2<=req1;
 if(I_display_frame&&pending_valid)begin
 front_slot<=pending_slot;O_front_addr<=BASE+pending_slot*STRIDE;O_front_valid<=1;O_front_fid<=pending_fid;O_front_capture_us<=pending_capture;O_front_native_us<=pending_native;O_front_received_us<=pending_received;O_front_style<=pending_style;O_front_capture_valid<=pending_capvalid;pending_valid<=0;
 end
 case(state)
 0:if(pending_rows!=0)begin bank<=choose_row;last_drained<=choose_row;descriptor<=choose_row?desc1:desc0;word_index<=0;state<=1;end
 1:begin
 if(row_number==0)begin
 write_slot<=available_slot;writing<=1;writing_fid<=row_fid;writing_capture<=descriptor[48:25];writing_native<=descriptor[24:1];writing_style<=descriptor[50:49];writing_capvalid<=descriptor[0];expected_row<=0;state<=2;
 end else if(writing&&row_fid==writing_fid&&row_number==expected_row&&descriptor[48:25]==writing_capture&&descriptor[24:1]==writing_native&&descriptor[50:49]==writing_style&&descriptor[0]==writing_capvalid)state<=2;
 else begin if(writing)O_sequence_fault<=1;writing<=0;state<=4;end
 end
 2:state<=3;
 3:if(I_ddr_ready)begin
 if(word_index==WORDS-1)begin
 if(row_number==H-1)begin
 pending_slot<=write_slot;pending_fid<=writing_fid;pending_capture<=writing_capture;pending_native<=writing_native;pending_style<=writing_style;pending_capvalid<=writing_capvalid;pending_received<=I_time_us;pending_valid<=1;writing<=0;
 end else expected_row<=row_number+1'b1;
 state<=4;
 end else begin word_index<=word_index+1'b1;state<=2;end
 end
 4:begin ack[bank]<=req2[bank];state<=0;end
 endcase
 end end
endmodule
