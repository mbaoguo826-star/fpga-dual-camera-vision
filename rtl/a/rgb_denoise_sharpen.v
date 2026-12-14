`timescale 1ns/1ps
// Two-bit group lookahead. Keep group predicates so mapping cannot expand
// an8-bit compare into a serial six-LUT chain before the pixel select.
module isp_lt8_lut(input [7:0] I_a,I_b,output O_lt);
 (* keep="true" *) wire [3:0] less2;
 (* keep="true" *) wire [2:0] equal2;
 assign less2[3]=I_a[7:6]<I_b[7:6];assign equal2[2]=I_a[7:6]==I_b[7:6];
 assign less2[2]=I_a[5:4]<I_b[5:4];assign equal2[1]=I_a[5:4]==I_b[5:4];
 assign less2[1]=I_a[3:2]<I_b[3:2];assign equal2[0]=I_a[3:2]==I_b[3:2];
 assign less2[0]=I_a[1:0]<I_b[1:0];
 assign O_lt=less2[3] | (equal2[2]&less2[2]) |
  (equal2[2]&equal2[1]&less2[1]) | (equal2[2]&equal2[1]&equal2[0]&less2[0]);
endmodule
// Exact 19-comparator median. Legacy: 18 sorting clocks; runtime: nine
// sorting clocks plus shared RAM delay. Six arithmetic clocks: total24, no DSP.
module isp_median_sharp_lane #(parameter RUNTIME_CONTROL=0, LEVEL_CONTROL=0) (
 input wire I_clk, input wire [71:0] I_window,
 input wire [2:0] I_gain, output reg [7:0] O_pixel,
 input wire [1:0] I_median_enable,input wire [7:0] I_center_aligned,
 input wire [7:0] I_median_aligned,I_mean_aligned,
 output wire [7:0] O_median_ready,O_mean_ready
);
 function [7:0] lo; input [7:0] a,b; begin lo=(a<b)?a:b; end endfunction
 function [7:0] hi; input [7:0] a,b; begin hi=(a<b)?b:a; end endfunction
 reg [7:0] pre0[0:8],s0[0:8];
 reg cmp0_0_1;
 reg cmp0_3_4;
 reg cmp0_6_7;
 reg [7:0] pre1[0:8],s1[0:8];
 reg cmp1_1_2;
 reg cmp1_4_5;
 reg cmp1_7_8;
 reg [7:0] pre2[0:8],s2[0:8];
 reg cmp2_0_1;
 reg cmp2_3_4;
 reg cmp2_6_7;
 reg [7:0] pre3[0:8],s3[0:6];
 reg cmp3_0_3;
 reg cmp3_1_4;
 reg cmp3_2_5;
 reg [7:0] pre4[0:6],s4[0:3];
 reg cmp4_0_1;
 reg cmp4_2_3;
 reg cmp4_5_6;
 reg [7:0] pre5[0:3],s5[0:2];
 reg cmp5_2_3;
 reg [7:0] pre6[0:2],s6[0:2];
 reg cmp6_0_1;
 reg [7:0] pre7[0:2],s7[0:1];
 reg cmp7_1_2;
 reg [7:0] pre8[0:1],s8[0:0];
 reg cmp8_0_1;
 reg [11:0] a0[0:4],a1[0:2],a2[0:1],sum9;
 reg [17:0] prod_a,prod_b,prod57;
 reg [7:0] mean6,mean7,mean8,m9,m10,m11,m12;
 reg signed [8:0] diff9;
 reg signed [11:0] t0,t1,t2,sum11,t2_11,prod12;
 reg signed [12:0] add13;
 reg [2:0] gain_pipe[0:19];
 reg [7:0] mean_align[0:8];
 reg [17:0] median_mode;
 assign O_median_ready=s8[0];assign O_mean_ready=mean8;
 reg [1:0] nr_level_pipe[0:17];
 reg [7:0] blended_pixel,blended_mean;
 function [7:0] blend_nr;input [7:0] center,median;input [1:0] level;reg [9:0] s;begin
  case(level)
   0:blend_nr=center;
   1:begin s={2'b0,center}+{2'b0,median}+10'd1;blend_nr=s[8:1];end
   2:begin s={2'b0,center}+{1'b0,median,1'b0}+{2'b0,median}+10'd2;blend_nr=s[9:2];end
   default:blend_nr=median;
  endcase
 end endfunction
 wire [7:0] base_pixel=LEVEL_CONTROL ? blended_pixel : RUNTIME_CONTROL ? (median_mode[17] ? I_median_aligned : I_center_aligned) : s8[0];
 wire [7:0] base_mean=LEVEL_CONTROL ? blended_mean : RUNTIME_CONTROL ? I_mean_aligned : mean_align[8];
 wire [18:0] fast_lt;
 generate if(RUNTIME_CONTROL)begin:g_fast_compare
  isp_lt8_lut cmp0(I_window[0+:8],I_window[8+:8],fast_lt[0]);
  isp_lt8_lut cmp1(I_window[24+:8],I_window[32+:8],fast_lt[1]);
  isp_lt8_lut cmp2(I_window[48+:8],I_window[56+:8],fast_lt[2]);
  isp_lt8_lut cmp3(s0[1],s0[2],fast_lt[3]);
  isp_lt8_lut cmp4(s0[4],s0[5],fast_lt[4]);
  isp_lt8_lut cmp5(s0[7],s0[8],fast_lt[5]);
  isp_lt8_lut cmp6(s1[0],s1[1],fast_lt[6]);
  isp_lt8_lut cmp7(s1[3],s1[4],fast_lt[7]);
  isp_lt8_lut cmp8(s1[6],s1[7],fast_lt[8]);
  isp_lt8_lut cmp9(s2[0],s2[3],fast_lt[9]);
  isp_lt8_lut cmp10(s2[2],s2[5],fast_lt[10]);
  isp_lt8_lut cmp11(s2[1],s2[4],fast_lt[11]);
  isp_lt8_lut cmp12(s3[0],s3[1],fast_lt[12]);
  isp_lt8_lut cmp13(s3[2],s3[3],fast_lt[13]);
  isp_lt8_lut cmp14(s3[5],s3[6],fast_lt[14]);
  isp_lt8_lut cmp15(s4[2],s4[3],fast_lt[15]);
  isp_lt8_lut cmp16(s5[0],s5[1],fast_lt[16]);
  isp_lt8_lut cmp17(s6[1],s6[2],fast_lt[17]);
  isp_lt8_lut cmp18(s7[0],s7[1],fast_lt[18]);
 end else begin:g_legacy_compare assign fast_lt=19'd0;end endgenerate
 integer i;
 always @(posedge I_clk) begin
 median_mode<={median_mode[16:0],|I_median_enable};
 gain_pipe[0]<=I_gain;
 for(i=1;i<(LEVEL_CONTROL?20:19);i=i+1) gain_pipe[i]<=gain_pipe[i-1];
 if(!RUNTIME_CONTROL)begin
 pre0[0]<=I_window[0+:8];
 pre0[1]<=I_window[8+:8];
 pre0[2]<=I_window[16+:8];
 pre0[3]<=I_window[24+:8];
 pre0[4]<=I_window[32+:8];
 pre0[5]<=I_window[40+:8];
 pre0[6]<=I_window[48+:8];
 pre0[7]<=I_window[56+:8];
 pre0[8]<=I_window[64+:8];
 cmp0_0_1<=(I_window[0+:8]<I_window[8+:8]);
 cmp0_3_4<=(I_window[24+:8]<I_window[32+:8]);
 cmp0_6_7<=(I_window[48+:8]<I_window[56+:8]);
 s0[0]<=cmp0_0_1?pre0[0]:pre0[1];
 s0[1]<=cmp0_0_1?pre0[1]:pre0[0];
 s0[2]<=pre0[2];
 s0[3]<=cmp0_3_4?pre0[3]:pre0[4];
 s0[4]<=cmp0_3_4?pre0[4]:pre0[3];
 s0[5]<=pre0[5];
 s0[6]<=cmp0_6_7?pre0[6]:pre0[7];
 s0[7]<=cmp0_6_7?pre0[7]:pre0[6];
 s0[8]<=pre0[8];
 pre1[0]<=s0[0];
 pre1[1]<=s0[1];
 pre1[2]<=s0[2];
 pre1[3]<=s0[3];
 pre1[4]<=s0[4];
 pre1[5]<=s0[5];
 pre1[6]<=s0[6];
 pre1[7]<=s0[7];
 pre1[8]<=s0[8];
 cmp1_1_2<=(s0[1]<s0[2]);
 cmp1_4_5<=(s0[4]<s0[5]);
 cmp1_7_8<=(s0[7]<s0[8]);
 s1[0]<=pre1[0];
 s1[1]<=cmp1_1_2?pre1[1]:pre1[2];
 s1[2]<=cmp1_1_2?pre1[2]:pre1[1];
 s1[3]<=pre1[3];
 s1[4]<=cmp1_4_5?pre1[4]:pre1[5];
 s1[5]<=cmp1_4_5?pre1[5]:pre1[4];
 s1[6]<=pre1[6];
 s1[7]<=cmp1_7_8?pre1[7]:pre1[8];
 s1[8]<=cmp1_7_8?pre1[8]:pre1[7];
 pre2[0]<=s1[0];
 pre2[1]<=s1[1];
 pre2[2]<=s1[2];
 pre2[3]<=s1[3];
 pre2[4]<=s1[4];
 pre2[5]<=s1[5];
 pre2[6]<=s1[6];
 pre2[7]<=s1[7];
 pre2[8]<=s1[8];
 cmp2_0_1<=(s1[0]<s1[1]);
 cmp2_3_4<=(s1[3]<s1[4]);
 cmp2_6_7<=(s1[6]<s1[7]);
 s2[0]<=cmp2_0_1?pre2[0]:pre2[1];
 s2[1]<=cmp2_0_1?pre2[1]:pre2[0];
 s2[2]<=pre2[2];
 s2[3]<=cmp2_3_4?pre2[3]:pre2[4];
 s2[4]<=cmp2_3_4?pre2[4]:pre2[3];
 s2[5]<=pre2[5];
 s2[6]<=cmp2_6_7?pre2[6]:pre2[7];
 s2[7]<=cmp2_6_7?pre2[7]:pre2[6];
 s2[8]<=pre2[8];
 pre3[0]<=s2[0];
 pre3[1]<=s2[1];
 pre3[2]<=s2[2];
 pre3[3]<=s2[3];
 pre3[4]<=s2[4];
 pre3[5]<=s2[5];
 pre3[6]<=s2[6];
 pre3[7]<=s2[7];
 pre3[8]<=s2[8];
 cmp3_0_3<=(s2[0]<s2[3]);
 cmp3_1_4<=(s2[1]<s2[4]);
 cmp3_2_5<=(s2[2]<s2[5]);
 s3[0]<=cmp3_0_3?pre3[3]:pre3[0];
 s3[1]<=pre3[6];
 s3[2]<=cmp3_2_5?pre3[2]:pre3[5];
 s3[3]<=pre3[8];
 s3[4]<=cmp3_1_4?pre3[1]:pre3[4];
 s3[5]<=cmp3_1_4?pre3[4]:pre3[1];
 s3[6]<=pre3[7];
 pre4[0]<=s3[0];
 pre4[1]<=s3[1];
 pre4[2]<=s3[2];
 pre4[3]<=s3[3];
 pre4[4]<=s3[4];
 pre4[5]<=s3[5];
 pre4[6]<=s3[6];
 cmp4_0_1<=(s3[0]<s3[1]);
 cmp4_2_3<=(s3[2]<s3[3]);
 cmp4_5_6<=(s3[5]<s3[6]);
 s4[0]<=cmp4_0_1?pre4[1]:pre4[0];
 s4[1]<=cmp4_2_3?pre4[2]:pre4[3];
 s4[2]<=pre4[4];
 s4[3]<=cmp4_5_6?pre4[5]:pre4[6];
 pre5[0]<=s4[0];
 pre5[1]<=s4[1];
 pre5[2]<=s4[2];
 pre5[3]<=s4[3];
 cmp5_2_3<=(s4[2]<s4[3]);
 s5[0]<=pre5[0];
 s5[1]<=cmp5_2_3?pre5[3]:pre5[2];
 s5[2]<=pre5[1];
 pre6[0]<=s5[0];
 pre6[1]<=s5[1];
 pre6[2]<=s5[2];
 cmp6_0_1<=(s5[0]<s5[1]);
 s6[0]<=cmp6_0_1?pre6[0]:pre6[1];
 s6[1]<=cmp6_0_1?pre6[1]:pre6[0];
 s6[2]<=pre6[2];
 pre7[0]<=s6[0];
 pre7[1]<=s6[1];
 pre7[2]<=s6[2];
 cmp7_1_2<=(s6[1]<s6[2]);
 s7[0]<=pre7[0];
 s7[1]<=cmp7_1_2?pre7[1]:pre7[2];
 pre8[0]<=s7[0];
 pre8[1]<=s7[1];
 cmp8_0_1<=(s7[0]<s7[1]);
 s8[0]<=cmp8_0_1?pre8[1]:pre8[0];
 end else begin
 s0[0]<=fast_lt[0]?I_window[0+:8]:I_window[8+:8];
 s0[1]<=fast_lt[0]?I_window[8+:8]:I_window[0+:8];
 s0[2]<=I_window[16+:8];
 s0[3]<=fast_lt[1]?I_window[24+:8]:I_window[32+:8];
 s0[4]<=fast_lt[1]?I_window[32+:8]:I_window[24+:8];
 s0[5]<=I_window[40+:8];
 s0[6]<=fast_lt[2]?I_window[48+:8]:I_window[56+:8];
 s0[7]<=fast_lt[2]?I_window[56+:8]:I_window[48+:8];
 s0[8]<=I_window[64+:8];
 s1[0]<=s0[0];
 s1[1]<=fast_lt[3]?s0[1]:s0[2];
 s1[2]<=fast_lt[3]?s0[2]:s0[1];
 s1[3]<=s0[3];
 s1[4]<=fast_lt[4]?s0[4]:s0[5];
 s1[5]<=fast_lt[4]?s0[5]:s0[4];
 s1[6]<=s0[6];
 s1[7]<=fast_lt[5]?s0[7]:s0[8];
 s1[8]<=fast_lt[5]?s0[8]:s0[7];
 s2[0]<=fast_lt[6]?s1[0]:s1[1];
 s2[1]<=fast_lt[6]?s1[1]:s1[0];
 s2[2]<=s1[2];
 s2[3]<=fast_lt[7]?s1[3]:s1[4];
 s2[4]<=fast_lt[7]?s1[4]:s1[3];
 s2[5]<=s1[5];
 s2[6]<=fast_lt[8]?s1[6]:s1[7];
 s2[7]<=fast_lt[8]?s1[7]:s1[6];
 s2[8]<=s1[8];
 s3[0]<=fast_lt[9]?s2[3]:s2[0];
 s3[1]<=s2[6];
 s3[2]<=fast_lt[10]?s2[2]:s2[5];
 s3[3]<=s2[8];
 s3[4]<=fast_lt[11]?s2[1]:s2[4];
 s3[5]<=fast_lt[11]?s2[4]:s2[1];
 s3[6]<=s2[7];
 s4[0]<=fast_lt[12]?s3[1]:s3[0];
 s4[1]<=fast_lt[13]?s3[2]:s3[3];
 s4[2]<=s3[4];
 s4[3]<=fast_lt[14]?s3[5]:s3[6];
 s5[0]<=s4[0];
 s5[1]<=fast_lt[15]?s4[3]:s4[2];
 s5[2]<=s4[1];
 s6[0]<=fast_lt[16]?s5[0]:s5[1];
 s6[1]<=fast_lt[16]?s5[1]:s5[0];
 s6[2]<=s5[2];
 s7[0]<=s6[0];
 s7[1]<=fast_lt[17]?s6[1]:s6[2];
 s8[0]<=fast_lt[18]?s7[1]:s7[0];
 end
 for(i=0;i<4;i=i+1) a0[i]<={4'b0,I_window[(2*i)*8+:8]}+{4'b0,I_window[(2*i+1)*8+:8]};
 a0[4]<={4'b0,I_window[64+:8]};
 a1[0]<=a0[0]+a0[1]; a1[1]<=a0[2]+a0[3]; a1[2]<=a0[4];
 a2[0]<=a1[0]+a1[1]; a2[1]<=a1[2]; sum9<=a2[0]+a2[1];
 // 57*s = (64*s - 8*s) + s: same two pipeline clocks, one fewer adder.
 prod_a<=({6'b0,sum9}<<6)-({6'b0,sum9}<<3);
 prod_b<={6'b0,sum9}; prod57<=prod_a+prod_b;
 mean6<=prod57[16:9]; mean7<=mean6; mean8<=mean7;
 if(!RUNTIME_CONTROL)begin mean_align[0]<=mean8;for(i=1;i<9;i=i+1)mean_align[i]<=mean_align[i-1];end
 if(LEVEL_CONTROL)begin
  nr_level_pipe[0]<=I_median_enable;
  for(i=1;i<18;i=i+1)nr_level_pipe[i]<=nr_level_pipe[i-1];
  blended_pixel<=blend_nr(I_center_aligned,I_median_aligned,nr_level_pipe[17]);
  blended_mean<=I_mean_aligned;
 end
 diff9<=$signed({1'b0,base_pixel})-$signed({1'b0,base_mean}); m9<=base_pixel;
 t0<=gain_pipe[LEVEL_CONTROL?19:18][0] ? {{3{diff9[8]}},diff9} : 12'sd0;
 t1<=gain_pipe[LEVEL_CONTROL?19:18][1] ? ($signed({{3{diff9[8]}},diff9})<<<1) : 12'sd0;
 t2<=gain_pipe[LEVEL_CONTROL?19:18][2] ? ($signed({{3{diff9[8]}},diff9})<<<2) : 12'sd0;
 m10<=m9;
 sum11<=t0+t1; t2_11<=t2; m11<=m10;
 prod12<=sum11+t2_11; m12<=m11;
 add13<=$signed({5'b0,m12})+$signed({prod12[11],prod12});
 if(add13<0) O_pixel<=0; else if(add13>255) O_pixel<=255; else O_pixel<=add13[7:0];
 end
endmodule

// Three independent synchronous line RAMs. The currently written row is
// forwarded; RAM read-during-write data from that bank is never selected.
// Normal output is delayed one row; the final row drains after input ends.
module rgb_denoise_sharpen #(
 parameter IMG_WIDTH=1024, IMG_HEIGHT=600, SHARP_GAIN_INIT=3,
 parameter GAIN_AUTO_CYCLE=0, CYCLE_FRAMES=120, BYPASS=0, RUNTIME_CONTROL=0, LEVEL_CONTROL=0
)(
 input wire I_clk,I_rst_n,I_tvalid,I_tuser,I_tlast,
 input wire [95:0] I_tdata, input wire [2:0] I_sharp_gain,
 input wire O_tready, output wire I_tready,
 output wire O_tvalid,O_tuser,O_tlast, output wire [95:0] O_tdata,
 output wire [2:0] O_gain_used, output reg O_drain_abort,
 input wire [1:0] I_median_enable
);
 localparam WORDS=IMG_WIDTH/4,PIPE=LEVEL_CONTROL?25:24;
 function integer bits; input integer n; integer v; begin
 bits=1; for(v=n-1;v>1;v=v>>1) bits=bits+1; end endfunction
 localparam AW=bits(WORDS), RH=bits(IMG_HEIGHT);
 reg [2:0] gain_active;
 reg median_active;
 reg [1:0] nr_level_active;
 reg [31:0] auto_frames;
 assign O_gain_used=gain_active;
 assign I_tready=1'b1;
 always @(posedge I_clk or negedge I_rst_n) begin
  if(!I_rst_n) begin gain_active<=SHARP_GAIN_INIT; auto_frames<=0;median_active<=1;nr_level_active<=3; end
  else if(I_tuser) begin
   if(RUNTIME_CONTROL)median_active<=|I_median_enable;
   if(LEVEL_CONTROL)nr_level_active<=I_median_enable;
   if(!GAIN_AUTO_CYCLE) gain_active<=I_sharp_gain;
   else if(auto_frames==CYCLE_FRAMES-1) begin gain_active<=gain_active+1'b1; auto_frames<=0; end
   else auto_frames<=auto_frames+1'b1;
  end
 end
 generate if(BYPASS) begin: g_bypass
  localparam BYPASS_PIPE=15;
  reg [95:0] d[0:BYPASS_PIPE-1]; reg [BYPASS_PIPE-1:0] v,u,l; reg pending_user; integer j;
  always @(posedge I_clk or negedge I_rst_n) begin
   if(!I_rst_n) begin v<=0;u<=0;l<=0;pending_user<=0;O_drain_abort<=0;end
   else begin
    // AWB may notify before valid; attach that marker to the next payload.
    if(I_tuser) pending_user<=!I_tvalid;
    else if(I_tvalid) pending_user<=0;
    v<={v[BYPASS_PIPE-2:0],I_tvalid};u<={u[BYPASS_PIPE-2:0],I_tvalid && (pending_user || I_tuser)};l<={l[BYPASS_PIPE-2:0],I_tvalid && I_tlast};
    d[0]<=I_tdata; for(j=1;j<BYPASS_PIPE;j=j+1) d[j]<=d[j-1];
   end
  end
  assign O_tvalid=v[BYPASS_PIPE-1];assign O_tuser=u[BYPASS_PIPE-1];assign O_tlast=l[BYPASS_PIPE-1];assign O_tdata=d[BYPASS_PIPE-1];
 end else begin: g_filter
  reg [95:0] ram0[0:WORDS-1],ram1[0:WORDS-1],ram2[0:WORDS-1];
  reg [95:0] rd0,rd1,rd2;
  reg [AW-1:0] in_word,drain_word;
  reg [RH-1:0] in_row;
  reg [1:0] write_bank,tail_bank;
  reg draining,tail_busy;
  wire [AW-1:0] iw=I_tuser ? {AW{1'b0}} : in_word;
  wire [RH-1:0] ir=I_tuser ? {RH{1'b0}} : in_row;
  wire [1:0] ib=I_tuser ? 2'd0 : write_bank;
  wire input_line_end=I_tlast || (I_tuser ? (WORDS==1) : (in_word==WORDS-1));
  wire input_last_row=I_tuser ? (IMG_HEIGHT==1) : (in_row==IMG_HEIGHT-1);
  wire tail_request=draining && !I_tuser;
  wire request=tail_request || I_tvalid;
  wire [AW-1:0] address=tail_request ? drain_word : iw;
  always @(posedge I_clk) begin
   if(request) begin rd0<=ram0[address];rd1<=ram1[address];rd2<=ram2[address];end
   if(I_tvalid && !tail_request) case(ib)
    0:ram0[iw]<=I_tdata;1:ram1[iw]<=I_tdata;2:ram2[iw]<=I_tdata;
   endcase
  end
  reg rq_valid,rq_tail,rq_tail_done; reg [AW-1:0] rq_word; reg [RH-1:0] rq_row;
  reg [1:0] rq_bank; reg [95:0] rq_data;
  reg tv,tt; reg [AW-1:0] tw; reg [RH-1:0] tr;
  reg [287:0] triple;
  reg [95:0] above,centre,below;
  always @* begin
   above=0;centre=0;below=rq_data;
   if(rq_tail) begin
    case(rq_bank)
     0:begin centre=rd0;above=rd2;end
     1:begin centre=rd1;above=rd0;end
     2:begin centre=rd2;above=rd1;end
    endcase
    below=centre;
   end else case(rq_bank)
    0:begin centre=rd2;above=rd1;end
    1:begin centre=rd0;above=rd2;end
    2:begin centre=rd1;above=rd0;end
   endcase
   if(rq_row==0) above=centre;
  end
  reg [287:0] left_word,centre_word;
  reg [AW-1:0] cw; reg [RH-1:0] cr;
  reg ct,flush_pending,window_valid,window_user,window_last,window_tail;
  reg [71:0] window[0:11];
  wire emit_word=flush_pending || (tv && tw!=0);
  wire [287:0] right_word=flush_pending ? centre_word : triple;
  wire [95:0] filtered;
  reg [PIPE-1:0] vp,up,lp,tp;
  integer row,pix,ch;
  // Shared 32x96 synchronous RAM aligns the unfiltered centre to stage18.
  // Its read is17 clocks behind the current write pointer, then one RAM
  // output clock; no large per-lane centre shift-register banks are needed.
  wire [95:0] center_aligned,median_aligned,mean_aligned,median_ready,mean_ready;
  if(RUNTIME_CONTROL)begin:g_center_delay
   reg [95:0] mem[0:31];reg [4:0] addr;reg [95:0] value;
   // Nine compact sorter clocks, then nine RAM delay clocks, retain stage18.
   reg [191:0] sort_mem[0:31];reg [191:0] sort_value;
   wire [95:0] center_now;genvar c;
   for(c=0;c<12;c=c+1)begin:g_center_channel
    assign center_now[c*8+:8]=window[c][32+:8];
   end
   always @(posedge I_clk or negedge I_rst_n)
    if(!I_rst_n)addr<=0;else addr<=addr+1'b1;
   always @(posedge I_clk)begin
    mem[addr]<=center_now;value<=mem[addr-5'd17];
    sort_mem[addr]<={mean_ready,median_ready};sort_value<=sort_mem[addr-5'd8];
   end
   assign {mean_aligned,median_aligned}=sort_value;
   assign center_aligned=value;
  end else begin:g_no_center_delay
   assign center_aligned=96'd0;assign median_aligned=96'd0;assign mean_aligned=96'd0;
  end
  genvar lane;
  for(lane=0;lane<12;lane=lane+1) begin: g_lane
   isp_median_sharp_lane #(.RUNTIME_CONTROL(RUNTIME_CONTROL),.LEVEL_CONTROL(LEVEL_CONTROL)) core(I_clk,window[lane],gain_active,filtered[lane*8+:8],(LEVEL_CONTROL ? nr_level_active : {1'b0,median_active}),center_aligned[lane*8+:8],median_aligned[lane*8+:8],mean_aligned[lane*8+:8],median_ready[lane*8+:8],mean_ready[lane*8+:8]);
  end
  assign O_tvalid=vp[PIPE-1]; assign O_tuser=vp[PIPE-1] && up[PIPE-1]; assign O_tlast=vp[PIPE-1] && lp[PIPE-1];
  assign O_tdata=vp[PIPE-1]?filtered:96'd0;
  // Payload and metadata are qualified by the resettable valid pipeline.
  // Keeping these flops free of reset/emit enables avoids a 432-load CE net.
  always @(posedge I_clk) begin
    rq_word<=address;rq_row<=tail_request ? IMG_HEIGHT-1 : ir-1'b1;
    rq_bank<=tail_request ? tail_bank : ib;rq_tail<=tail_request;rq_data<=I_tdata;
    tw<=rq_word;tr<=rq_row;tt<=rq_tail_done;triple<={below,centre,above};
    if(tv) begin
      left_word<=tw==0 ? triple : centre_word;
      centre_word<=triple;cw<=tw;cr<=tr;ct<=tt;
    end
   for(row=0;row<3;row=row+1) for(pix=0;pix<4;pix=pix+1) for(ch=0;ch<3;ch=ch+1) begin
      if(pix==0) window[pix*3+ch][row*24+:8]<=cw==0 ? centre_word[row*96+ch*8+:8] : left_word[row*96+72+ch*8+:8];
      else window[pix*3+ch][row*24+:8]<=centre_word[row*96+(pix-1)*24+ch*8+:8];
      window[pix*3+ch][row*24+8+:8]<=centre_word[row*96+pix*24+ch*8+:8];
      if(pix==3) window[pix*3+ch][row*24+16+:8]<=cw==WORDS-1 ? centre_word[row*96+72+ch*8+:8] : right_word[row*96+ch*8+:8];
      else window[pix*3+ch][row*24+16+:8]<=centre_word[row*96+(pix+1)*24+ch*8+:8];
     end
  end
  // The tail address is zero while idle and advances only during draining.
  always @(posedge I_clk or negedge I_rst_n) begin
    if(!I_rst_n) drain_word<=0;
    else if(I_tuser || !draining) drain_word<=0;
    else if(drain_word==WORDS-1) drain_word<=0;
    else drain_word<=drain_word+1'b1;
  end
  always @(posedge I_clk) rq_tail_done<=tail_request && drain_word==WORDS-1;
  always @(posedge I_clk or negedge I_rst_n) begin
   if(!I_rst_n) begin
    in_word<=0;in_row<=0;write_bank<=0;tail_bank<=0;draining<=0;
    tail_busy<=0;O_drain_abort<=0;rq_valid<=0;tv<=0;flush_pending<=0;
    window_valid<=0;window_user<=0;window_last<=0;window_tail<=0;
    vp<=0;up<=0;lp<=0;tp<=0;
   end else begin
    if(tp[PIPE-1]) tail_busy<=0;
    rq_valid<=request && (tail_request || ir!=0);
    tv<=rq_valid;
    if(tail_request) begin
     if(drain_word==WORDS-1) begin draining<=0;end
    end
    if(I_tuser) begin
     if(tail_busy && !tp[PIPE-1]) O_drain_abort<=1;
     draining<=0;tail_busy<=0;
     rq_valid<=0;
     tv<=0;flush_pending<=0;window_valid<=0;window_user<=0;window_last<=0;window_tail<=0;
     vp<=0;up<=0;lp<=0;tp<=0;
    end
    // A frame marker chooses constant counter values directly, avoiding a
    // wide reset-to-zero mux before the row/word incrementers.
    if(I_tuser) begin
     in_word<=(I_tvalid && !input_line_end) ? 1 : 0;
     in_row<=(I_tvalid && input_line_end) ? 1 : 0;
     write_bank<=(I_tvalid && input_line_end) ? 1 : 0;
    end else if(I_tvalid && !draining) begin
     if(input_line_end) begin
      in_word<=0;
      in_row<=in_row+1'b1;write_bank<=(write_bank==2)?0:write_bank+1'b1;
     end else in_word<=in_word+1'b1;
    end
    if(I_tvalid && !tail_request && input_line_end && input_last_row)
     begin draining<=1;tail_bank<=ib;tail_busy<=1;end
    if(!I_tuser) begin
     window_valid<=emit_word;window_user<=emit_word && cr==0 && cw==0;
     window_last<=emit_word && cw==WORDS-1;window_tail<=emit_word && ct;
     flush_pending<=0;
 
     if(tv) begin
      if(tw==WORDS-1) flush_pending<=1;
     end
     vp<={vp[PIPE-2:0],window_valid};up<={up[PIPE-2:0],window_user};
     lp<={lp[PIPE-2:0],window_last};tp<={tp[PIPE-2:0],window_tail};
    end
   end
  end
 end endgenerate
endmodule
