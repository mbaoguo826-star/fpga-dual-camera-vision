`timescale 1ns / 1ps

// Four-pixel RAW10 black-level correction for a BGGR Bayer stream.
// Pixel order in I_tdata is pix3 at [39:30] through pix0 at [9:0].
module blc #(
    parameter [9:0] OFFSET_B  = 10'd64,
    parameter [9:0] OFFSET_GB = 10'd64,
    parameter [9:0] OFFSET_GR = 10'd64,
    parameter [9:0] OFFSET_R  = 10'd64,
    parameter RUNTIME_CONTROL=0, LEVEL_CONTROL=0
) (
    input  wire        I_clk,
    input  wire        I_rst_n,
    input  wire        I_tvalid,
    input  wire        I_tuser,
    input  wire        I_tlast,
    input  wire [39:0] I_tdata,
    input  wire        O_tready,
    output wire        I_tready,
    input wire [1:0] I_enable,
    output reg         O_tvalid,
    output reg         O_tuser,
    output reg         O_tlast,
    output reg  [39:0] O_tdata
);

    reg row_parity;
    reg enable_active;
    always @(posedge I_clk or negedge I_rst_n)
      if(!I_rst_n)enable_active<=1'b1;
      else if(I_tuser && RUNTIME_CONTROL)enable_active<=|I_enable;
    wire enabled=!RUNTIME_CONTROL || (I_tuser ? I_enable : enable_active);
    reg [1:0] level_active;
    always @(posedge I_clk or negedge I_rst_n)
      if(!I_rst_n)level_active<=2;else if(I_tuser && LEVEL_CONTROL)level_active<=I_enable;
    wire [1:0] level_used=LEVEL_CONTROL ? (I_tuser ? I_enable : level_active) : 2'd2;
    function [9:0] offset_scaled;input [9:0] value;input [1:0] level;reg [10:0] s;begin
      case(level)0:s=0;1:s={1'b0,value}>>1;2:s={1'b0,value};default:s={1'b0,value}+({1'b0,value}>>1);endcase
      offset_scaled=s[10] ? 10'd1023 : s[9:0];
    end endfunction
    wire pixel_row_parity = I_tuser ? 1'b0 : row_parity;
    wire [9:0] offset_0 = enabled ? offset_scaled(pixel_row_parity ? OFFSET_GR : OFFSET_B,level_used) : 10'd0;
    wire [9:0] offset_1 = enabled ? offset_scaled(pixel_row_parity ? OFFSET_R : OFFSET_GB,level_used) : 10'd0;
    wire [9:0] offset_2 = offset_0;
    wire [9:0] offset_3 = offset_1;

    function [9:0] subtract_floor_zero;
        input [9:0] pixel;
        input [9:0] offset;
        begin
            if (pixel >= offset)
                subtract_floor_zero = pixel - offset;
            else
                subtract_floor_zero = 10'd0;
        end
    endfunction

    // tuser marks the first row of a frame. tlast is the row-boundary
    // event; its current cycle still uses the parity of the row being ended.
    always @(posedge I_clk or negedge I_rst_n) begin
        if (!I_rst_n) begin
            row_parity <= 1'b0;
            O_tvalid   <= 1'b0;
            O_tuser    <= 1'b0;
            O_tlast    <= 1'b0;
            O_tdata    <= 40'd0;
        end else begin
            if (I_tuser)
                row_parity <= 1'b0;
            else if (I_tlast)
                row_parity <= ~row_parity;

            O_tvalid <= I_tvalid;
            O_tuser  <= I_tuser;
            O_tlast  <= I_tlast;
            O_tdata  <= {
                subtract_floor_zero(I_tdata[39:30], offset_3),
                subtract_floor_zero(I_tdata[29:20], offset_2),
                subtract_floor_zero(I_tdata[19:10], offset_1),
                subtract_floor_zero(I_tdata[ 9: 0], offset_0)
            };
        end
    end

    // This path is free-running in the current design. Keep ready transparent
    // for interface compatibility; the top level fixes O_tready high.
    assign I_tready = O_tready;

endmodule
