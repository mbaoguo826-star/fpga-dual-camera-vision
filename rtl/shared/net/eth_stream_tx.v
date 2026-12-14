`timescale 1ns/1ps
// A packet owner supplies each payload byte exactly when O_ready is asserted.
// Removes duplicate TX cache. Extra interpacket idle allows the single-buffer peer
// to drain/commit its verified payload. This MAC does not claim back-to-back line-rate RX.
module eth_stream_tx #(parameter MAX_PAYLOAD=512,parameter[47:0]LOCAL_MAC=48'h020000000001,PEER_MAC=48'h020000000002,parameter[15:0]TYPE=16'h88b5)(
 input I_clk,I_rst_n,I_start,input[15:0]I_length,input I_valid,input[7:0]I_data,
 output O_ready,output reg O_done,O_fault,output reg[7:0]O_gmii_data,output reg O_gmii_en);
 reg[1:0]state;reg[15:0]length,index,body_len;reg[3:0]pre;reg[15:0]gap;reg[1:0]fcs_index;reg[31:0]crc,fcs;reg[7:0]b;
 assign O_ready=state==1&&pre==8&&index>=14&&index<length+14;
 function[31:0]next_crc;input[31:0]c;input[7:0]d;integer k;reg[31:0]v;begin v=c;for(k=0;k<8;k=k+1)v=(v[0]^d[k])?((v>>1)^32'hedb88320):(v>>1);next_crc=v;end endfunction
 always @*begin b=0;if(index<6)b=PEER_MAC>>(8*(5-index));else if(index<12)b=LOCAL_MAC>>(8*(11-index));else if(index==12)b=TYPE[15:8];else if(index==13)b=TYPE[7:0];else if(index<length+14)b=I_data;end
 always @(posedge I_clk or negedge I_rst_n)begin
 if(!I_rst_n)begin state<=0;length<=0;index<=0;body_len<=0;pre<=0;gap<=0;fcs_index<=0;crc<=32'hffffffff;fcs<=0;O_done<=0;O_fault<=0;O_gmii_data<=0;O_gmii_en<=0;end
 else begin O_done<=0;O_gmii_en<=0;
 case(state)
 0:if(I_start)begin if(I_length==0||I_length>MAX_PAYLOAD)O_fault<=1;else begin length<=I_length;body_len<=I_length<46?60:I_length+14;index<=0;pre<=0;crc<=32'hffffffff;state<=1;end end
 1:begin
  O_gmii_en<=1;
  if(pre<8)begin O_gmii_data<=pre==7?8'hd5:8'h55;pre<=pre+1'b1;end
  else if(O_ready&&!I_valid)begin O_fault<=1;O_gmii_en<=0;gap<=0;state<=3;end
  else begin O_gmii_data<=b;crc<=next_crc(crc,b);if(index==body_len-1)begin fcs<=~next_crc(crc,b);fcs_index<=0;state<=2;end else index<=index+1'b1;end
 end
 2:begin O_gmii_en<=1;O_gmii_data<=fcs>>(8*fcs_index);if(fcs_index==3)begin state<=3;gap<=0;end else fcs_index<=fcs_index+1'b1;end
 3:if(gap==MAX_PAYLOAD+15)begin state<=0;O_done<=1;end else gap<=gap+1'b1;
 endcase
 end end
endmodule
