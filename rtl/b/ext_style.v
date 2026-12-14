`timescale 1ns/1ps
// Two-cycle causal 3x3 Sobel filter, preserving the original stream latency.
// Window ends at the output pixel: its mathematical center is one pixel
// up/left. First two rows/columns are excluded from edge detection.
// 0 passthrough; 1 RGB 3:3:3; 2 Sobel edges; 3 RGB 2:2:2 + wider black ink.
module ext_style #(parameter integer EDGE_THRESHOLD=48)(
 input I_clk,I_rst_n,I_frame,I_de,input [11:0] I_x,I_y,
 input [23:0] I_rgb,input [1:0] I_mode,input I_split,output reg [23:0] O_rgb);
 // Three rotating row banks: write current row, read previous two rows.
 // No same-edge RAM-read -> RAM-write data path is required.
 (* ram_style="block" *) reg [7:0] row0[0:1023],row1[0:1023],row2[0:1023];
 reg [7:0] read0,read1,read2;
 reg [1:0] write_bank,bank_d;
 wire [7:0] gray=({2'b0,I_rgb[23:18]}+{1'b0,I_rgb[15:9]}+{2'b0,I_rgb[7:2]});
 wire [7:0] above=bank_d==0 ? read2 : bank_d==1 ? read0 : read1;
 wire [7:0] above2=bank_d==0 ? read1 : bank_d==1 ? read2 : read0;
 reg [7:0] gray_d,top_l1,top_l2,mid_l1,mid_l2,cur_l1,cur_l2;
 reg [23:0] rgb_d;reg [11:0] x_d,y_d;reg valid_d,last_edge;
 reg [1:0] mode_active;reg split_active;
 wire [9:0] sx_pos={2'b0,above2}+{1'b0,above,1'b0}+{2'b0,gray_d};
 wire [9:0] sx_neg={2'b0,top_l2}+{1'b0,mid_l2,1'b0}+{2'b0,cur_l2};
 wire [9:0] sy_pos={2'b0,cur_l2}+{1'b0,cur_l1,1'b0}+{2'b0,gray_d};
 wire [9:0] sy_neg={2'b0,top_l2}+{1'b0,top_l1,1'b0}+{2'b0,above2};
 wire [9:0] gx=sx_pos>=sx_neg ? sx_pos-sx_neg : sx_neg-sx_pos;
 wire [9:0] gy=sy_pos>=sy_neg ? sy_pos-sy_neg : sy_neg-sy_pos;
 wire [10:0] magnitude={1'b0,gx}+{1'b0,gy};
 wire edge_on=valid_d && x_d>=2 && y_d>=2 && magnitude>=EDGE_THRESHOLD;
 wire ink_on=edge_on || (valid_d && x_d>2 && y_d>=2 && last_edge);
 wire [23:0] quantized={rgb_d[23:21],rgb_d[23:21],rgb_d[23:22],
                       rgb_d[15:13],rgb_d[15:13],rgb_d[15:14],
                       rgb_d[7:5],rgb_d[7:5],rgb_d[7:6]};
 wire [23:0] cartoon={rgb_d[23:22],rgb_d[23:22],rgb_d[23:22],rgb_d[23:22],
                     rgb_d[15:14],rgb_d[15:14],rgb_d[15:14],rgb_d[15:14],
                     rgb_d[7:6],rgb_d[7:6],rgb_d[7:6],rgb_d[7:6]};
 // Synchronous read-before-write banks; the write bank is not selected
 // for either previous-row tap, so its read/write collision is irrelevant.
 always @(posedge I_clk)if(I_de)begin
  read0<=row0[I_x[9:0]];read1<=row1[I_x[9:0]];read2<=row2[I_x[9:0]];
  if(write_bank==0)row0[I_x[9:0]]<=gray;
  if(write_bank==1)row1[I_x[9:0]]<=gray;
  if(write_bank==2)row2[I_x[9:0]]<=gray;
 end
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin write_bank<=0;bank_d<=0;mode_active<=0;split_active<=0;rgb_d<=0;gray_d<=0;
   x_d<=0;y_d<=0;valid_d<=0;last_edge<=0;top_l1<=0;top_l2<=0;
   mid_l1<=0;mid_l2<=0;cur_l1<=0;cur_l2<=0;O_rgb<=0;end
  else begin
   bank_d<=write_bank;
   if(I_frame)begin mode_active<=I_mode;split_active<=I_split;write_bank<=0;end
   else if(I_de && I_x==1023)write_bank<=write_bank==2 ? 0 : write_bank+1'b1;
   rgb_d<=I_rgb;gray_d<=gray;x_d<=I_x;y_d<=I_y;valid_d<=I_de;
   if(I_de)begin
    top_l1<=above2;top_l2<=top_l1;mid_l1<=above;mid_l2<=mid_l1;
    cur_l1<=gray_d;cur_l2<=cur_l1;
   end
   last_edge<=edge_on;
   if(split_active && x_d<512)O_rgb<=rgb_d;
   else case(mode_active)
    1:O_rgb<=quantized;
    2:O_rgb<=edge_on ? 24'hffffff : 24'h000000;
    3:O_rgb<=ink_on ? 24'h000000 : cartoon;
    default:O_rgb<=rgb_d;
   endcase
  end
 end
endmodule
