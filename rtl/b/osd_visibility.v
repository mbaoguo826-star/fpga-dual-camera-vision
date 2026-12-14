`timescale 1ns/1ps
// Switches active low. Debounce together, then commit only at a video frame boundary.
module osd_visibility #(parameter DB=20)(input I_clk,I_rst_n,I_frame,input[1:0]I_switches_n,output reg[1:0]O_visible);
(* async_reg="true",keep="true" *)reg[1:0]sync1,sync2;
reg[1:0]candidate,stable;reg[DB-1:0]count;
always @(posedge I_clk or negedge I_rst_n)
if(!I_rst_n)begin sync1<=0;sync2<=0;candidate<=0;stable<=0;count<=0;O_visible<=3;end
else begin
sync1<=I_switches_n;sync2<=sync1;
if(sync2!=candidate)begin candidate<=sync2;count<=0;end
else if(!(&count))count<=count+1'b1;else stable<=candidate;
if(I_frame)O_visible<=~stable;
end
endmodule
