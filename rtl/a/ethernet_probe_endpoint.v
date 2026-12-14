`timescale 1ns/1ps
module ethernet_probe_endpoint #(parameter ROLE_B=0,TX_MAX=(ROLE_B?64:272),RX_MAX=(ROLE_B?272:64))(input I_sys_clk,I_sys_rst_n,
 input I_eth_rxc,I_eth_rx_ctl,input[3:0]I_eth_rxd,output O_eth_txc,O_eth_tx_ctl,output[3:0]O_eth_txd,
 output O_eth_mdc,inout IO_eth_mdio,output O_eth_reset_n,
 input I_tx_start,input[15:0]I_tx_length,input I_tx_valid,input[7:0]I_tx_data,output O_tx_ready,O_tx_done,
 output O_rx_valid,O_rx_first,O_rx_last,output[7:0]O_rx_data,output[15:0]O_rx_length,
 output O_net_rst_n,O_link,O_configured,O_fault,output[31:0]O_rx_good,O_rx_bad,O_rx_busy);
 localparam[47:0]LOCAL_MAC=ROLE_B?48'h020000000002:48'h020000000001;
 localparam[47:0]PEER_MAC=ROLE_B?48'h020000000001:48'h020000000002;
 reg[20:0]por=0;wire sys_ready=I_sys_rst_n&&(&por);
 always @(posedge I_sys_clk)if(!I_sys_rst_n)por<=0;else if(!(&por))por<=por+1'b1;
 assign O_eth_reset_n=sys_ready;
 wire configured,cfg_fault;wire[31:0]phy_id;
 yt8511_config cfg(I_sys_clk,sys_ready,O_eth_mdc,IO_eth_mdio,configured,cfg_fault,phy_id);
 wire[7:0]gmii_rx,gmii_tx;wire gmii_dv,gmii_er,gmii_en,link,duplex;wire[1:0]speed;wire rxclk;
 wire link_gigabit=link&&duplex&&speed==2'b10;
 // The PHY is configured for its own ~2ns TX clock delay; no extra 90-degree FPGA delay.
 eth_ph1p_rgmii #(.DEVICE("PH1P"),.ASYNCRST("ENABLE"),.PIPEMODE("PIPED")) rg(
 .tx_reset(!sys_ready),.rx_reset(!sys_ready),.speed_10_100(1'b0),
 .rgmii_txd(O_eth_txd),.rgmii_tx_ctl(O_eth_tx_ctl),.rgmii_txc(O_eth_txc),
 .rgmii_rxd(I_eth_rxd),.rgmii_rx_ctl(I_eth_rx_ctl),.rgmii_rxc(I_eth_rxc),
 .link_status(link),.clock_speed(speed),.duplex_status(duplex),.gmii_txc_en(1'b1),
 .gmii_txd(gmii_tx),.gmii_tx_en(gmii_en),.gmii_tx_er(1'b0),.gmii_crs(),.gmii_col(),
 .gmii_rxd(gmii_rx),.gmii_rx_dv(gmii_dv),.gmii_rx_er(gmii_er),
 .tx_clk(I_eth_rxc),.tx_clk_90(I_eth_rxc),.rgmii_txc_en(1'b0),.rgmii_txc_en_shift(1'b1),.rx_rgmii_clk(rxclk));
 (* async_reg="true" *)reg[2:0]enable_sync;
 always @(posedge I_eth_rxc or negedge sys_ready)if(!sys_ready)enable_sync<=0;else enable_sync<={enable_sync[1:0],configured};
 // SYS50 watchdog detects a stopped recovered clock even if the last in-band link register was high.
 reg[7:0]rx_watch;always @(posedge I_eth_rxc or negedge sys_ready)if(!sys_ready)rx_watch<=0;else rx_watch<=rx_watch+1'b1;
 (* async_reg="true" *)reg[1:0]watch_sync;reg watch_last,clock_alive;reg[15:0]watch_timeout;
 always @(posedge I_sys_clk or negedge sys_ready)begin
 if(!sys_ready)begin watch_sync<=0;watch_last<=0;clock_alive<=0;watch_timeout<=0;end
 else begin watch_sync<={watch_sync[0],rx_watch[7]};watch_last<=watch_sync[1];
 if(watch_sync[1]!=watch_last)begin watch_timeout<=0;clock_alive<=1;end
 else if(watch_timeout<50000)watch_timeout<=watch_timeout+1'b1;else clock_alive<=0;
 end end
 wire eth_qualified=enable_sync[2]&&link_gigabit&&clock_alive;
 (* async_reg="true" *)reg[1:0]run_sync;
 always @(posedge I_eth_rxc or negedge eth_qualified)if(!eth_qualified)run_sync<=0;else run_sync<={run_sync[0],1'b1};
 wire eth_ready=run_sync[1];
 localparam RX_CW=32;wire[RX_CW-1:0]rx_good,rx_bad,rx_busy;
 assign O_rx_good=rx_good;assign O_rx_bad=rx_bad;assign O_rx_busy=rx_busy;
 wire txfault;
 // Keep PHY transmit clock and management active; send Ethernet idle only.
 assign gmii_tx=8'b0; assign gmii_en=1'b0; assign txfault=1'b0;
 assign O_tx_ready=1'b0; assign O_tx_done=1'b0;
 // Aligned fabric stage separates RGMII capture from packet ERAM hold paths.
 (* keep="true" *) reg[7:0]rx_data_pipe;
 (* keep="true" *) reg rx_dv_pipe,rx_er_pipe;
 always @(posedge I_eth_rxc or negedge sys_ready)
 if(!sys_ready)begin rx_data_pipe<=0;rx_dv_pipe<=0;rx_er_pipe<=0;end
 else begin rx_data_pipe<=gmii_rx;rx_dv_pipe<=gmii_dv;rx_er_pipe<=gmii_er;end
 eth_verified_rx_compact #(.MAX_PAYLOAD(RX_MAX),.NATIVE_RAM(RX_MAX>512),.COUNTER_BITS(RX_CW),.LOCAL_MAC(LOCAL_MAC),.PEER_MAC(PEER_MAC)) rx(I_eth_rxc,eth_ready,rx_dv_pipe,rx_er_pipe,rx_data_pipe,O_rx_valid,O_rx_first,O_rx_last,O_rx_data,O_rx_length,rx_good,rx_bad,rx_busy);
 assign O_net_rst_n=eth_ready;assign O_link=eth_ready;assign O_configured=configured;
 assign O_fault=cfg_fault||txfault||O_rx_bad!=0||O_rx_busy!=0;
endmodule
