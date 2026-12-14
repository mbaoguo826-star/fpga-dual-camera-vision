`timescale 1ns/1ps
// Native dual-clock simple dual-port ERAM. NOREG = one synchronous address/read cycle.
// Behavioral branch is only the simulation model; TD always elaborates the native primitive.
module stereo_ram_dp #(parameter DW=16,AW=10)(input I_write_clk,I_read_clk,I_write,input[AW-1:0]I_write_addr,I_read_addr,input[DW-1:0]I_data,output[DW-1:0]O_data);
`ifdef STEREO_SIM
 reg[DW-1:0]mem[0:(1<<AW)-1];reg[DW-1:0]q;
 always @(posedge I_write_clk)if(I_write)mem[I_write_addr]<=I_data;
 always @(posedge I_read_clk)q<=mem[I_read_addr];
 assign O_data=q;
`else
 PH1P_LOGIC_ERAM #(.DATA_WIDTH_A(DW),.DATA_WIDTH_B(DW),.ADDR_WIDTH_A(AW),.ADDR_WIDTH_B(AW),.DATA_DEPTH_A(2**AW),.DATA_DEPTH_B(2**AW),
 .MODE("PDPW"),.REGMODE_A("NOREG"),.REGMODE_B("NOREG"),.IMPLEMENT("20K"),.CLKMODE("ASYNC"),
 .DEBUGGABLE("NO"),.FORCE_KEEP("ON"),.PACKABLE("NO"),.WRITEMODE_A("NORMAL"),.WRITEMODE_B("NORMAL"),.INIT_FILE("NONE"),.FILL_ALL("NONE")) native_ram(
 .dia(I_data),.dib({DW{1'b0}}),.addra(I_write_addr),.addrb(I_read_addr),.cea(1'b1),.ceb(1'b1),.ocea(1'b0),.oceb(1'b0),
 .clka(I_write_clk),.clkb(I_read_clk),.wea(I_write),.web(1'b0),.bea(1'b0),.beb(1'b0),.rsta(1'b0),.rstb(1'b0),
 .ecc_sbiterrinj(1'b0),.ecc_dbiterrinj(1'b0),.ecc_sbiterr(),.ecc_dbiterr(),.doa(),.dob(O_data));
`endif
endmodule
