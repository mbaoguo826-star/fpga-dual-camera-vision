`timescale 1ns/1ps
// Passive RGB stream observer. The FIFO and histogram engine have no ready
// output and no connection back to the video path. Histogram bins are 20-bit:
// 16-bit bins would overflow for a uniform 1024x600 image.
// Two histogram banks preserve the previous frame while clearing/collecting
// the current frame. Each word costs one FIFO load + eight pixel cycles.
module frame_stats #(
 parameter IMG_WIDTH=1024,IMG_HEIGHT=600,BUF_WORDS=384,OVF_THRESH=352,HIST_BINS=256
)(
 input wire I_clk,I_rst_n,I_tvalid,I_tuser,I_tlast,
 input wire [95:0] I_tdata,input wire [9:0] I_stat_addr,
 output reg [31:0] O_stat_data,output reg O_frame_done,O_overflow
);
 function integer bits;input integer n;integer v;begin
 bits=1;for(v=n-1;v>1;v=v>>1) bits=bits+1;end endfunction
 localparam AW=bits(BUF_WORDS),TOTAL=IMG_WIDTH*IMG_HEIGHT;
 localparam IDLE=0,READ_BIN=1,WRITE_BIN=2;
 reg [95:0] fifo[0:BUF_WORDS-1],word_data;
 reg [AW-1:0] wr,rd;reg [AW:0] used;
 // Exact occupancy flags updated with used, not a delayed overflow decision.
 reg used_over_threshold,used_full;
 reg [1:0] state,pixel;
 reg bank,shadow_bank,have_frame,clearing,clear_both;
 reg [7:0] clear_addr;
 reg [19:0] hr0[0:HIST_BINS-1],hg0[0:HIST_BINS-1],hb0[0:HIST_BINS-1];
 reg [19:0] hr1[0:HIST_BINS-1],hg1[0:HIST_BINS-1],hb1[0:HIST_BINS-1];
 reg [19:0] rr0,rg0,rb0,rr1,rg1,rb1;
 wire [23:0] current_pixel=word_data[pixel*24+:24];
 reg [23:0] pending_pixel;
 wire ov_now=used_over_threshold || (I_tvalid && used_full);
 wire load_word=have_frame && !clearing && state==IDLE && used!=0 && !O_overflow && !ov_now && !I_tuser;
 wire push=I_tvalid && have_frame && !O_overflow && !ov_now && !I_tuser;
 wire fifo_write=(I_tuser && I_tvalid) || push;
 wire [AW-1:0] fifo_write_addr=I_tuser ? {AW{1'b0}} : wr;
 wire read_bin=state==READ_BIN && !clearing && !O_overflow && !ov_now;
 wire update_bin=state==WRITE_BIN && !clearing && !O_overflow && !ov_now && !I_tuser;
 wire [7:0] ar0=(!bank && read_bin)?current_pixel[23:16]:I_stat_addr[7:0];
 wire [7:0] ag0=(!bank && read_bin)?current_pixel[15:8]:I_stat_addr[7:0];
 wire [7:0] ab0=(!bank && read_bin)?current_pixel[7:0]:I_stat_addr[7:0];
 wire [7:0] ar1=(bank && read_bin)?current_pixel[23:16]:I_stat_addr[7:0];
 wire [7:0] ag1=(bank && read_bin)?current_pixel[15:8]:I_stat_addr[7:0];
 wire [7:0] ab1=(bank && read_bin)?current_pixel[7:0]:I_stat_addr[7:0];
 // Exactly one synchronous read address and one write address per bank/channel.
 always @(posedge I_clk) begin
  rr0<=hr0[ar0];rg0<=hg0[ag0];rb0<=hb0[ab0];
  rr1<=hr1[ar1];rg1<=hg1[ag1];rb1<=hb1[ab1];
  if(clearing && !I_tuser) begin
   if(!bank || clear_both) begin hr0[clear_addr]<=0;hg0[clear_addr]<=0;hb0[clear_addr]<=0;end
   if(bank || clear_both) begin hr1[clear_addr]<=0;hg1[clear_addr]<=0;hb1[clear_addr]<=0;end
  end else if(update_bin) begin
   if(bank) begin hr1[pending_pixel[23:16]]<=rr1+1'b1;hg1[pending_pixel[15:8]]<=rg1+1'b1;hb1[pending_pixel[7:0]]<=rb1+1'b1;end
   else begin hr0[pending_pixel[23:16]]<=rr0+1'b1;hg0[pending_pixel[15:8]]<=rg0+1'b1;hb0[pending_pixel[7:0]]<=rb0+1'b1;end
  end
  if(fifo_write) fifo[fifo_write_addr]<=I_tdata;
  if(load_word) word_data<=fifo[rd];
 end
 reg [31:0] sum_r,sum_g,sum_b,px_count,sat_hi,sat_lo,seq;
 reg [7:0] min_r,min_g,min_b,max_r,max_g,max_b;
 reg [31:0] s_sum_r,s_sum_g,s_sum_b,s_px,s_hi,s_lo,s_seq;
 reg [23:0] s_min,s_max;reg s_valid,s_overflow;
 reg frame_full;
 wire complete=frame_full && used==0 && state==IDLE && !O_overflow;
 always @(posedge I_clk or negedge I_rst_n) begin
  if(!I_rst_n) begin
   wr<=0;rd<=0;used<=0;used_over_threshold<=0;used_full<=0;state<=IDLE;pixel<=0;bank<=0;shadow_bank<=1;
   have_frame<=0;clearing<=1;clear_both<=1;clear_addr<=0;
   sum_r<=0;sum_g<=0;sum_b<=0;px_count<=0;frame_full<=0;sat_hi<=0;sat_lo<=0;seq<=0;
   min_r<=255;min_g<=255;min_b<=255;max_r<=0;max_g<=0;max_b<=0;
   s_sum_r<=0;s_sum_g<=0;s_sum_b<=0;s_px<=0;s_hi<=0;s_lo<=0;s_seq<=0;
   s_min<=0;s_max<=0;s_valid<=0;s_overflow<=0;O_frame_done<=0;O_overflow<=0;
  end else begin
   O_frame_done<=0;
   if(I_tuser) begin
    if(have_frame) begin
     s_sum_r<=sum_r;s_sum_g<=sum_g;s_sum_b<=sum_b;s_px<=px_count;s_hi<=sat_hi;s_lo<=sat_lo;
     s_min<={min_r,min_g,min_b};s_max<={max_r,max_g,max_b};
     s_valid<=complete;s_overflow<=!complete;O_frame_done<=complete;
     if(complete) begin seq<=seq+1'b1;s_seq<=seq+1'b1;end
     else s_seq<=seq;
     shadow_bank<=bank;bank<=~bank;
    end
    clear_both<=!have_frame;have_frame<=1;clearing<=1;clear_addr<=0;
    wr<=I_tvalid?1:0;rd<=0;used<=I_tvalid?1:0;
    used_over_threshold<=I_tvalid && (OVF_THRESH<1);used_full<=I_tvalid && (BUF_WORDS==1);state<=IDLE;pixel<=0;
    O_overflow<=0;sum_r<=0;sum_g<=0;sum_b<=0;px_count<=0;frame_full<=0;sat_hi<=0;sat_lo<=0;
    min_r<=255;min_g<=255;min_b<=255;max_r<=0;max_g<=0;max_b<=0;
   end else begin
    if(clearing) begin
     if(clear_addr==HIST_BINS-1) begin clearing<=0;clear_both<=0;end
     else clear_addr<=clear_addr+1'b1;
    end
    if(ov_now) begin frame_full<=0;O_overflow<=1;used<=0;used_over_threshold<=0;used_full<=0;state<=IDLE;end
    else if(!O_overflow) begin
     case({push,load_word})
      2'b10:begin used<=used+1'b1;used_over_threshold<=(used>=OVF_THRESH);used_full<=(used==BUF_WORDS-1);end
      2'b01:begin used<=used-1'b1;used_over_threshold<=(used>OVF_THRESH+1);used_full<=0;end
      default:used<=used;
     endcase
     if(push) wr<=(wr==BUF_WORDS-1)?0:wr+1'b1;
     if(load_word) begin rd<=(rd==BUF_WORDS-1)?0:rd+1'b1;pixel<=0;state<=READ_BIN;end
     else if(read_bin) begin pending_pixel<=current_pixel;state<=WRITE_BIN;end
     else if(update_bin) begin
      sum_r<=sum_r+pending_pixel[23:16];sum_g<=sum_g+pending_pixel[15:8];sum_b<=sum_b+pending_pixel[7:0];px_count<=px_count+1'b1;frame_full<=(px_count==TOTAL-1);
      if(pending_pixel[23:16]<min_r) min_r<=pending_pixel[23:16];
      if(pending_pixel[15:8]<min_g) min_g<=pending_pixel[15:8];
      if(pending_pixel[7:0]<min_b) min_b<=pending_pixel[7:0];
      if(pending_pixel[23:16]>max_r) max_r<=pending_pixel[23:16];
      if(pending_pixel[15:8]>max_g) max_g<=pending_pixel[15:8];
      if(pending_pixel[7:0]>max_b) max_b<=pending_pixel[7:0];
      if(pending_pixel[23:16]==255 || pending_pixel[15:8]==255 || pending_pixel[7:0]==255) sat_hi<=sat_hi+1'b1;
      if(pending_pixel==0) sat_lo<=sat_lo+1'b1;
      if(pixel==3) state<=IDLE;else begin pixel<=pixel+1'b1;state<=READ_BIN;end
     end
    end
   end
  end
 end
 reg [9:0] addr_q;reg read_bank,read_valid;
 always @(posedge I_clk or negedge I_rst_n) begin
  if(!I_rst_n) begin addr_q<=10'h3ff;read_bank<=1;read_valid<=0;end
  else begin addr_q<=I_stat_addr;read_bank<=shadow_bank;read_valid<=s_valid || s_overflow;end
 end
 always @* begin
  O_stat_data=0;
  if(read_valid) case(addr_q[9:8])
   0:O_stat_data={12'd0,read_bank?rr1:rr0};
   1:O_stat_data={12'd0,read_bank?rg1:rg0};
   2:O_stat_data={12'd0,read_bank?rb1:rb0};
   3:case(addr_q[7:0])
    0:O_stat_data=s_sum_r;1:O_stat_data=s_sum_g;2:O_stat_data=s_sum_b;3:O_stat_data=s_px;
    4:O_stat_data={s_min,8'd0};5:O_stat_data={s_max,8'd0};6:O_stat_data=s_hi;7:O_stat_data=s_lo;
    8:O_stat_data={29'd0,s_overflow,s_valid,1'b0};9:O_stat_data=s_seq;
    default:O_stat_data=0;
   endcase
  endcase
 end
endmodule
