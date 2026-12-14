`timescale 1ns/1ps
// Two active-low board keys: select item, toggle item. Hold both to restore.
module isp_algorithm_control #(
 parameter CLK_HZ=100000000,TICK_HZ=1000,DEBOUNCE_SAMPLES=20,HOLD_MS=1000
)(input I_clk,I_rst_n,input [1:0] I_buttons,output reg [7:0] O_config,output reg [2:0] O_selected);
 function integer bits;input integer n;integer v;begin bits=1;for(v=n-1;v>1;v=v>>1)bits=bits+1;end endfunction
 localparam DIV=CLK_HZ/TICK_HZ;
 reg [bits(DIV)-1:0] tick_count;
 wire sample=tick_count==DIV-1;
 (* async_reg="true" *) reg [1:0] button_d1,button_d2;
 reg [1:0] stable,pressed;reg [bits(DEBOUNCE_SAMPLES)-1:0] debounce[0:1];
 reg [bits(HOLD_MS+1)-1:0] hold_count;integer k;
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin tick_count<=0;button_d1<=2'b11;button_d2<=2'b11;stable<=2'b11;pressed<=0;debounce[0]<=0;debounce[1]<=0;end
  else begin
   button_d1<=I_buttons;button_d2<=button_d1;pressed<=0;
   if(sample)begin
    tick_count<=0;
    for(k=0;k<2;k=k+1)begin
     if(button_d2[k]==stable[k])debounce[k]<=0;
     else if(debounce[k]==DEBOUNCE_SAMPLES-1)begin
      stable[k]<=button_d2[k];debounce[k]<=0;pressed[k]<=!button_d2[k];
     end else debounce[k]<=debounce[k]+1'b1;
    end
   end else tick_count<=tick_count+1'b1;
  end
 end
 always @(posedge I_clk or negedge I_rst_n)begin
  if(!I_rst_n)begin O_config<=8'hdf;O_selected<=0;hold_count<=0;end
  else begin
   if(sample)begin
    if(stable==0)begin
     if(hold_count<HOLD_MS)hold_count<=hold_count+1'b1;
     if(hold_count==HOLD_MS-1)begin O_config<=8'hdf;O_selected<=0;end
    end else hold_count<=0;
   end
   if(stable!=0)begin
    if(pressed[0])O_selected<=O_selected+1'b1;
    else if(pressed[1])O_config<=O_config ^ (8'b1<<O_selected);
   end
  end
 end
endmodule

// Bundled-data mailbox. Snapshot remains stable until acknowledged; request,
// acknowledgement and payload each cross through two destination flops.
// One extra destination clock after request detection provides settling time.
module isp_control_mailbox #(
 parameter WIDTH=11,parameter [WIDTH-1:0] DEFAULT_VALUE={3'd0,8'hdf}
)(input I_src_clk,I_dst_clk,I_rst_n,input [WIDTH-1:0] I_value,output reg [WIDTH-1:0] O_value);
 // Each clock releases its own reset after two local rising edges.
 (* async_reg="true" *) reg [1:0] src_reset,dst_reset;
 always @(posedge I_src_clk or negedge I_rst_n)
  if(!I_rst_n)src_reset<=0;else src_reset<={src_reset[0],1'b1};
 always @(posedge I_dst_clk or negedge I_rst_n)
  if(!I_rst_n)dst_reset<=0;else dst_reset<={dst_reset[0],1'b1};
 reg [WIDTH-1:0] snapshot;reg request,ack;
 (* async_reg="true" *) reg ack_d1,ack_d2,req_d1,req_d2;
 (* async_reg="true" *) reg [WIDTH-1:0] payload_d1,payload_d2;
 reg pending;
 always @(posedge I_src_clk or negedge src_reset[1])begin
  if(!src_reset[1])begin snapshot<=DEFAULT_VALUE;request<=0;ack_d1<=0;ack_d2<=0;end
  else begin
   ack_d1<=ack;ack_d2<=ack_d1;
   if(ack_d2==request && I_value!=snapshot)begin snapshot<=I_value;request<=~request;end
  end
 end
 always @(posedge I_dst_clk or negedge dst_reset[1])begin
  if(!dst_reset[1])begin req_d1<=0;req_d2<=0;payload_d1<=DEFAULT_VALUE;payload_d2<=DEFAULT_VALUE;ack<=0;pending<=0;O_value<=DEFAULT_VALUE;end
  else begin
   req_d1<=request;req_d2<=req_d1;payload_d1<=snapshot;payload_d2<=payload_d1;
   if(pending)begin O_value<=payload_d2;ack<=req_d2;pending<=0;end
   else if(req_d2!=ack)pending<=1;
  end
 end
endmodule
