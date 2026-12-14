`timescale 1ns / 1ps

// Active-low reset synchronizer for the ISP clock domain.
// Assertion is asynchronous; release takes two I_clk rising edges.
module isp_rst_sync (
    input  wire I_clk,
    input  wire I_rst_n_async,
    output wire O_rst_n_sync
);

    (* async_reg = "true" *) reg [1:0] rst_pipe;

    always @(posedge I_clk or negedge I_rst_n_async) begin
        if (!I_rst_n_async)
            rst_pipe <= 2'b00;
        else
            rst_pipe <= {rst_pipe[0], 1'b1};
    end

    assign O_rst_n_sync = rst_pipe[1];

endmodule
