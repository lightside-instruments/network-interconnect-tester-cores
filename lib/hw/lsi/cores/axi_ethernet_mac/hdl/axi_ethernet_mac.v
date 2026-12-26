// Fixed 1 Gb/s, full duplex. All CPU and DMA interfaces share axis_clk.
module axi_ethernet_mac (
    (* X_INTERFACE_PARAMETER = "ASSOCIATED_BUSIF s_axi:s_axis_txd:s_axis_txc:m_axis_rxd:m_axis_rxs, ASSOCIATED_RESET s_axi_aresetn" *)
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 axis_clk CLK" *)
    input wire axis_clk,
    input wire s_axi_aresetn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 axi_txd_arstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input wire axi_txd_arstn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 axi_txc_arstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input wire axi_txc_arstn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 axi_rxd_arstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input wire axi_rxd_arstn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:reset:1.0 axi_rxs_arstn RST" *)
    (* X_INTERFACE_PARAMETER = "POLARITY ACTIVE_LOW" *)
    input wire axi_rxs_arstn,
    (* X_INTERFACE_INFO = "xilinx.com:signal:clock:1.0 gtx_clk CLK" *)
    (* X_INTERFACE_PARAMETER = "FREQ_HZ 125000000" *)
    input wire gtx_clk,
    input wire clk_en,
    input wire [7:0] gmii_rxd,
    input wire gmii_rx_dv, gmii_rx_er,
    output wire [7:0] gmii_txd,
    output wire gmii_tx_en, gmii_tx_er,
    output wire mac_irq, interrupt,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWADDR" *)
    input wire [17:0] s_axi_awaddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWVALID" *)
    input wire s_axi_awvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi AWREADY" *)
    output wire s_axi_awready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WDATA" *)
    input wire [31:0] s_axi_wdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WSTRB" *)
    input wire [3:0] s_axi_wstrb,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WVALID" *)
    input wire s_axi_wvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi WREADY" *)
    output wire s_axi_wready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BRESP" *)
    output wire [1:0] s_axi_bresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BVALID" *)
    output wire s_axi_bvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi BREADY" *)
    input wire s_axi_bready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARADDR" *)
    input wire [17:0] s_axi_araddr,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARVALID" *)
    input wire s_axi_arvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi ARREADY" *)
    output wire s_axi_arready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RDATA" *)
    output wire [31:0] s_axi_rdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RRESP" *)
    output wire [1:0] s_axi_rresp,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RVALID" *)
    output wire s_axi_rvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:aximm:1.0 s_axi RREADY" *)
    input wire s_axi_rready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txd TDATA" *)
    input wire [31:0] s_axis_txd_tdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txd TKEEP" *)
    input wire [3:0] s_axis_txd_tkeep,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txd TVALID" *)
    input wire s_axis_txd_tvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txd TREADY" *)
    output wire s_axis_txd_tready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txd TLAST" *)
    input wire s_axis_txd_tlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txc TDATA" *)
    input wire [31:0] s_axis_txc_tdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txc TKEEP" *)
    input wire [3:0] s_axis_txc_tkeep,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txc TVALID" *)
    input wire s_axis_txc_tvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txc TREADY" *)
    output wire s_axis_txc_tready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 s_axis_txc TLAST" *)
    input wire s_axis_txc_tlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxd TDATA" *)
    output wire [31:0] m_axis_rxd_tdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxd TKEEP" *)
    output wire [3:0] m_axis_rxd_tkeep,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxd TVALID" *)
    output wire m_axis_rxd_tvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxd TREADY" *)
    input wire m_axis_rxd_tready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxd TLAST" *)
    output wire m_axis_rxd_tlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxs TDATA" *)
    output wire [31:0] m_axis_rxs_tdata,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxs TKEEP" *)
    output wire [3:0] m_axis_rxs_tkeep,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxs TVALID" *)
    output wire m_axis_rxs_tvalid,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxs TREADY" *)
    input wire m_axis_rxs_tready,
    (* X_INTERFACE_INFO = "xilinx.com:interface:axis:1.0 m_axis_rxs TLAST" *)
    output wire m_axis_rxs_tlast,
    (* X_INTERFACE_INFO = "xilinx.com:interface:mdio:1.0 mdio MDC" *)
    output wire mdio_mdc,
    (* X_INTERFACE_INFO = "xilinx.com:interface:mdio:1.0 mdio MDIO_I" *)
    input wire mdio_mdio_i,
    (* X_INTERFACE_INFO = "xilinx.com:interface:mdio:1.0 mdio MDIO_O" *)
    output wire mdio_mdio_o,
    (* X_INTERFACE_INFO = "xilinx.com:interface:mdio:1.0 mdio MDIO_T" *)
    output wire mdio_mdio_t
);
wire tx_enable, rx_enable, rx_good, tx_good;
wire reset = !s_axi_aresetn || !axi_txd_arstn || !axi_txc_arstn ||
             !axi_rxd_arstn || !axi_rxs_arstn;
(* ASYNC_REG="TRUE" *) reg [2:0] rst_sync = 3'b111;
always @(posedge gtx_clk or posedge reset)
    if (reset) rst_sync <= 3'b111;
    else rst_sync <= {rst_sync[1:0],1'b0};
(* ASYNC_REG="TRUE" *) reg [1:0] tx_sync, rx_sync;
always @(posedge gtx_clk) begin
    tx_sync <= rst_sync[2] ? 0 : {tx_sync[0],tx_enable};
    rx_sync <= rst_sync[2] ? 0 : {rx_sync[0],rx_enable};
end

// No hardware checksum offload. Drain every TX control transfer.
assign s_axis_txc_tready = !reset;
assign interrupt = 0;
assign mac_irq = 0;
wire [31:0] data;
wire [3:0] keep;
wire valid, ready, last, tx_ready;
assign s_axis_txd_tready = !reset && tx_ready;
eth_mac_1g_fifo #(.AXIS_DATA_WIDTH(32), .AXIS_KEEP_ENABLE(1)) mac (
    .rx_clk(gtx_clk), .tx_clk(gtx_clk), .logic_clk(axis_clk),
    .rx_rst(rst_sync[2]), .tx_rst(rst_sync[2]), .logic_rst(reset),
    .tx_axis_tdata(s_axis_txd_tdata), .tx_axis_tkeep(s_axis_txd_tkeep),
    .tx_axis_tlast(s_axis_txd_tlast), .tx_axis_tuser(1'b0),
    .tx_axis_tvalid(s_axis_txd_tvalid && !reset), .tx_axis_tready(tx_ready),
    .rx_axis_tdata(data), .rx_axis_tkeep(keep), .rx_axis_tlast(last),
    .rx_axis_tvalid(valid), .rx_axis_tready(ready),
    .gmii_rxd(gmii_rxd), .gmii_rx_dv(gmii_rx_dv), .gmii_rx_er(gmii_rx_er),
    .gmii_txd(gmii_txd), .gmii_tx_en(gmii_tx_en), .gmii_tx_er(gmii_tx_er),
    .rx_clk_enable(clk_en), .tx_clk_enable(clk_en),
    .rx_mii_select(1'b0), .tx_mii_select(1'b0),
    .cfg_tx_enable(tx_sync[1]), .cfg_rx_enable(rx_sync[1]), .cfg_ifg(8'd12),
    .rx_fifo_good_frame(rx_good), .tx_fifo_good_frame(tx_good)
);

axi_ethernet_mac_rx_status rx_status_inst (
    .axis_clk(axis_clk),
    .reset(reset),
    .data(data),
    .keep(keep),
    .valid(valid),
    .last(last),
    .ready(ready),
    .m_axis_rxd_tdata(m_axis_rxd_tdata),
    .m_axis_rxd_tkeep(m_axis_rxd_tkeep),
    .m_axis_rxd_tvalid(m_axis_rxd_tvalid),
    .m_axis_rxd_tready(m_axis_rxd_tready),
    .m_axis_rxd_tlast(m_axis_rxd_tlast),
    .m_axis_rxs_tdata(m_axis_rxs_tdata),
    .m_axis_rxs_tkeep(m_axis_rxs_tkeep),
    .m_axis_rxs_tvalid(m_axis_rxs_tvalid),
    .m_axis_rxs_tready(m_axis_rxs_tready),
    .m_axis_rxs_tlast(m_axis_rxs_tlast)
);

axi_ethernet_mac_cpu_regs cpu_regs_inst (
    .axis_clk(axis_clk),
    .s_axi_aresetn(s_axi_aresetn),
    .reset(reset),
    .tx_good(tx_good),
    .rx_good(rx_good),
    .tx_enable(tx_enable),
    .rx_enable(rx_enable),
    .s_axi_awaddr(s_axi_awaddr),
    .s_axi_awvalid(s_axi_awvalid),
    .s_axi_awready(s_axi_awready),
    .s_axi_wdata(s_axi_wdata),
    .s_axi_wstrb(s_axi_wstrb),
    .s_axi_wvalid(s_axi_wvalid),
    .s_axi_wready(s_axi_wready),
    .s_axi_bresp(s_axi_bresp),
    .s_axi_bvalid(s_axi_bvalid),
    .s_axi_bready(s_axi_bready),
    .s_axi_araddr(s_axi_araddr),
    .s_axi_arvalid(s_axi_arvalid),
    .s_axi_arready(s_axi_arready),
    .s_axi_rdata(s_axi_rdata),
    .s_axi_rresp(s_axi_rresp),
    .s_axi_rvalid(s_axi_rvalid),
    .s_axi_rready(s_axi_rready),
    .mdio_mdc(mdio_mdc),
    .mdio_mdio_i(mdio_mdio_i),
    .mdio_mdio_o(mdio_mdio_o),
    .mdio_mdio_t(mdio_mdio_t)
);
endmodule
