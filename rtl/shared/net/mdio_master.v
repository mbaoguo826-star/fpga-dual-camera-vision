`timescale 1ns/1ps
// Clause 22, full 32-bit preamble, data changes on falling MDC, samples on rising.
module mdio_master #(parameter HALF_DIV=20)(input I_clk,I_rst_n,I_start,I_read,input[4:0]I_phy,I_reg,input[15:0]I_wdata,
 output reg O_busy,O_done,O_error,output reg[15:0]O_rdata,output reg O_mdc,inout IO_mdio);
 reg[63:0]shift;reg read_op;reg[5:0]bit_index;reg[15:0]divider;
 wire release_bus=read_op&&bit_index>=46;
 assign IO_mdio=O_busy&&!release_bus?shift[63-bit_index]:1'bz;
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin O_busy<=0;O_done<=0;O_error<=0;O_rdata<=0;O_mdc<=0;shift<=0;read_op<=0;bit_index<=0;divider<=0;end
 else begin
 O_done<=0;
 if(!O_busy)begin
  O_mdc<=0;divider<=0;
  if(I_start)begin shift<={32'hffffffff,2'b01,(I_read?2'b10:2'b01),I_phy,I_reg,2'b10,I_wdata};read_op<=I_read;O_busy<=1;O_error<=0;O_rdata<=0;bit_index<=0;end
 end else if(divider==HALF_DIV-1)begin
  divider<=0;O_mdc<=~O_mdc;
  if(!O_mdc)begin
   if(read_op&&bit_index==47&&IO_mdio!==1'b0)O_error<=1;
   if(read_op&&bit_index>=48)O_rdata<={O_rdata[14:0],IO_mdio};
  end else if(bit_index==63)begin O_busy<=0;O_done<=1;O_mdc<=0;end
  else bit_index<=bit_index+1'b1;
 end else divider<=divider+1'b1;
 end end
endmodule
