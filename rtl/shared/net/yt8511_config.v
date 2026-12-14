`timescale 1ns/1ps
// YT8511C/H data sheet v1.11 PDF pages 57-58 (printed 55-56).
// RMW EXT0C: TX clock delay N=15 (about 2ns typical), RX internal delay enabled.
// Assumes 1Gbps RGMII TX clock is NOT additionally phase shifted in FPGA.
module yt8511_config #(parameter CLK_HZ=50000000,HALF_DIV=20)(input I_clk,I_rst_n,
 output O_mdc,inout IO_mdio,output reg O_configured,O_fault,output reg[31:0]O_phy_id);
 reg start;reg[3:0]step;reg submitted,read_op;reg[4:0]reg_addr;reg[15:0]wdata,ext_data;reg[31:0]wait_count;
 wire busy,done,error;wire[15:0]rdata;
 mdio_master #(.HALF_DIV(HALF_DIV)) m(I_clk,I_rst_n,start,read_op,5'd0,reg_addr,wdata,busy,done,error,rdata,O_mdc,IO_mdio);
 always @*begin
 read_op=0;reg_addr=0;wdata=0;
 case(step)
 0:begin read_op=1;reg_addr=2;end
 1:begin read_op=1;reg_addr=3;end
 2:begin reg_addr=30;wdata=16'h000c;end
 3:begin read_op=1;reg_addr=31;end
 4:begin reg_addr=31;wdata=(ext_data&16'hff0e)|16'h00f1;end
 5:begin read_op=1;reg_addr=31;end
 default:begin end
 endcase
 end
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin start<=0;step<=0;submitted<=0;wait_count<=0;ext_data<=0;O_configured<=0;O_fault<=0;O_phy_id<=0;end
 else begin
 start<=0;
 if(wait_count<CLK_HZ/50)wait_count<=wait_count+1'b1;
 else if(!O_configured&&!O_fault)begin
  if(!submitted&&!busy)begin start<=1;submitted<=1;end
  if(done)begin
   submitted<=0;
   if(error)O_fault<=1;
   else case(step)
    0:begin O_phy_id[31:16]<=rdata;step<=1;end
    1:begin O_phy_id[15:0]<=rdata;if({O_phy_id[31:16],rdata}==0||{O_phy_id[31:16],rdata}==32'hffffffff)O_fault<=1;else step<=2;end
    2:step<=3;
    3:begin ext_data<=rdata;step<=4;end
    4:step<=5;
    5:if((rdata&16'h00f1)==16'h00f1)O_configured<=1;else O_fault<=1;
    default:O_fault<=1;
   endcase
  end
 end
 end end
endmodule
