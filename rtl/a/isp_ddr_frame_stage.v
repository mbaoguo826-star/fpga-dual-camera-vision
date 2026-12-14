`timescale 1ns/1ps
// video_in requires a frame notification before payload so its async FIFO
// can reset. Register the complete input beat before the ERAM write port to
// avoid a direct AWB-register-to-ERAM hold path. Then notify from the
// processed frame and delay the aligned payload 32 clocks. Separate circular
// RAM addresses avoid read-during-write ambiguity.
module isp_ddr_frame_stage #(parameter LEAD_CYCLES=32)(
 input wire I_clk,I_rst_n,I_frame_start,I_valid,input wire [127:0] I_data,
 output wire O_frame_start,O_valid,output reg [127:0] O_data);
 function integer bits;input integer n;integer v;begin bits=1;for(v=n-1;v>1;v=v>>1)bits=bits+1;end endfunction
 localparam AW=bits(LEAD_CYCLES+1),DEPTH=2**AW;
 reg [127:0] input_data_reg;
 reg input_valid_reg;
 reg [127:0] memory[0:DEPTH-1];reg [AW-1:0] write_address;
 // Keep the synchronous RAM read aligned with the registered valid pipeline.
 wire [AW-1:0] read_address=write_address-(LEAD_CYCLES-1);
 reg [LEAD_CYCLES-1:0] valid_pipe;
 always @(posedge I_clk) begin
  input_data_reg<=I_data;
  memory[write_address]<=input_data_reg;O_data<=memory[read_address];
 end
 always @(posedge I_clk or negedge I_rst_n) begin
  if(!I_rst_n) begin write_address<=0;valid_pipe<=0;input_valid_reg<=0;end
  else begin write_address<=write_address+1'b1;input_valid_reg<=I_valid;valid_pipe<={valid_pipe[LEAD_CYCLES-2:0],input_valid_reg};end
 end
 // Preserve the known early notification/reset contract; only payload/valid
 // enter the extra data-path register.
 assign O_frame_start=I_frame_start;
 assign O_valid=valid_pipe[LEAD_CYCLES-1];
endmodule
