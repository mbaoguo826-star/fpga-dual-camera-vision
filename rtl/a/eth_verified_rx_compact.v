`timescale 1ns/1ps
// Store then commit only a complete CRC-checked Ethernet frame. No partial payload release.
// Output includes Ethernet padding; application length must be in the application header.
module eth_verified_rx_compact #(parameter MAX_PAYLOAD=512,NATIVE_RAM=0,COUNTER_BITS=32,parameter[47:0]LOCAL_MAC=48'h020000000002,PEER_MAC=48'h020000000001,parameter[15:0]TYPE=16'h88b5)(
 input I_clk,I_rst_n,I_gmii_dv,I_gmii_er,input[7:0]I_gmii_data,
 output reg O_valid,O_first,O_last,output wire[7:0]O_data,output reg[15:0]O_length,
 output wire[COUNTER_BITS-1:0]O_good,O_bad,O_busy_drop);
 // Same packet state machine. Only screen telemetry widths differ.
 reg[23:0]good_ctr;reg[7:0]bad_ctr,busy_ctr;
 assign O_good=good_ctr;assign O_bad=bad_ctr;assign O_busy_drop=busy_ctr;
 localparam WAIT=0,FRAME=1,OUTPUT=2;
 reg[1:0]state;reg[3:0]preamble;reg[15:0]count,out_index;reg[31:0]crc;reg bad;
 reg[47:0]dst,src;reg[15:0]kind;wire[7:0]read_data;
 assign O_data=read_data;
 generate if(NATIVE_RAM)begin:g_native
 localparam AW=$clog2(MAX_PAYLOAD+4);
 wire[AW-1:0]write_address=count-14;
 stereo_ram_dp #(.DW(8),.AW(AW)) packet_ram(I_clk,I_clk,state==FRAME&&I_gmii_dv&&count>=14&&count<MAX_PAYLOAD+18,
 write_address,out_index[AW-1:0],I_gmii_data,read_data);
 end else begin:g_inferred
 (* ram_style="block" *)reg[7:0]mem[0:MAX_PAYLOAD+3];reg[7:0]q;
 always @(posedge I_clk)begin
 if(state==FRAME&&I_gmii_dv&&count>=14&&count<MAX_PAYLOAD+18)mem[count-14]<=I_gmii_data;
 q<=mem[out_index];
 end
 assign read_data=q;
 end endgenerate
 reg busy_active;
 function[31:0]next_crc;input[31:0]c;input[7:0]d;integer k;reg[31:0]v;begin v=c;for(k=0;k<8;k=k+1)v=(v[0]^d[k])?((v>>1)^32'hedb88320):(v>>1);next_crc=v;end endfunction
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin state<=WAIT;preamble<=0;count<=0;out_index<=0;crc<=32'hffffffff;bad<=0;dst<=0;src<=0;kind<=0;O_valid<=0;O_first<=0;O_last<=0;O_length<=0;good_ctr<=0;bad_ctr<=0;busy_ctr<=0;busy_active<=0;end
 else begin
 O_valid<=0;O_first<=0;O_last<=0;
 case(state)
 WAIT:begin
  if(!I_gmii_dv)preamble<=0;
  else if(!I_gmii_er&&I_gmii_data==8'h55)begin if(preamble<7)preamble<=preamble+1'b1;end
  else if(!I_gmii_er&&I_gmii_data==8'hd5&&preamble==7)begin state<=FRAME;count<=0;crc<=32'hffffffff;dst<=0;src<=0;kind<=0;bad<=0;preamble<=0;end
  else preamble<=0;
 end
 FRAME:begin
  if(I_gmii_dv)begin
   crc<=next_crc(crc,I_gmii_data);if(I_gmii_er)bad<=1;
   if(count<6)dst<={dst[39:0],I_gmii_data};else if(count<12)src<={src[39:0],I_gmii_data};else if(count<14)kind<={kind[7:0],I_gmii_data};
   else if(count>=MAX_PAYLOAD+18)bad<=1;
   if(count!=16'hffff)count<=count+1'b1;else bad<=1;
  end else begin
   if(!bad&&count>=64&&count<=MAX_PAYLOAD+18&&crc==32'hdebb20e3&&(dst==LOCAL_MAC||dst==48'hffffffffffff)&&src==PEER_MAC&&kind==TYPE)begin
    O_length<=count-18;out_index<=0;state<=OUTPUT;good_ctr<=good_ctr+1'b1;
   end else begin state<=WAIT;if(!(&bad_ctr))bad_ctr<=bad_ctr+1'b1;end
  end
 end
 OUTPUT:begin
  O_valid<=1;O_first<=out_index==0;O_last<=out_index==O_length-1;
  if(out_index==O_length-1)begin state<=WAIT;preamble<=0;end else out_index<=out_index+1'b1;
  if(I_gmii_dv&&!busy_active&&!(&busy_ctr))busy_ctr<=busy_ctr+1'b1;
 end
 default:state<=WAIT;
 endcase
 busy_active<=I_gmii_dv;
 end end
endmodule
