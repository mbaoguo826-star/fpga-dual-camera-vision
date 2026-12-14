`timescale 1ns/1ps
// Native PH1P single-port ROM: NOREG retains one synchronous-read clock.
// Interface follows TD ip/depot/ROMF9F0D0P0_1.0/ROM/RTL/rom.v.
module isp_bram_rom #(parameter DW=10,AW=14,INIT_FILE="NONE")(
 input I_clk,input[AW-1:0]I_addr,output[DW-1:0]O_data);
 PH1P_LOGIC_ERAM #(
  .DATA_WIDTH_A(DW),.DATA_WIDTH_B(DW),.ADDR_WIDTH_A(AW),.ADDR_WIDTH_B(AW),
  .DATA_DEPTH_A(2**AW),.DATA_DEPTH_B(2**AW),.MODE("SP"),
  .REGMODE_A("NOREG"),.REGMODE_B("NOREG"),.IMPLEMENT("20K"),
  .DEBUGGABLE("NO"),.FORCE_KEEP("ON"),.PACKABLE("NO"),
  .WRITEMODE_A("NORMAL"),.WRITEMODE_B("NORMAL"),.CLKMODE("ASYNC"),
  .INIT_FILE(INIT_FILE),.FILL_ALL("NONE")) u_native_rom(
   .dia({DW{1'b0}}),.dib({DW{1'b0}}),.addra(I_addr),.addrb({AW{1'b0}}),
   .cea(1'b1),.ceb(1'b0),.ocea(1'b0),.oceb(1'b0),.clka(I_clk),.clkb(1'b0),
   .wea(1'b0),.web(1'b0),.bea(1'b0),.beb(1'b0),.rsta(1'b0),.rstb(1'b0),
   .ecc_sbiterrinj(1'b0),.ecc_dbiterrinj(1'b0),.ecc_sbiterr(),.ecc_dbiterr(),
   .doa(O_data),.dob());
endmodule
