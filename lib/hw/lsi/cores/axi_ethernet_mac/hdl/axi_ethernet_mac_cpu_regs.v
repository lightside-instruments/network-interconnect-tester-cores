module axi_ethernet_mac_cpu_regs (
    input wire axis_clk,
    input wire reset,
    input wire tx_good,
    input wire rx_good,
    output wire tx_enable,
    output wire rx_enable,
    input wire s_axi_aresetn,
    input wire [17:0] s_axi_awaddr,
    input wire s_axi_awvalid,
    output wire s_axi_awready,
    input wire [31:0] s_axi_wdata,
    input wire [3:0] s_axi_wstrb,
    input wire s_axi_wvalid,
    output wire s_axi_wready,
    output wire [1:0] s_axi_bresp,
    output wire s_axi_bvalid,
    input wire s_axi_bready,
    input wire [17:0] s_axi_araddr,
    input wire s_axi_arvalid,
    output wire s_axi_arready,
    output wire [31:0] s_axi_rdata,
    output wire [1:0] s_axi_rresp,
    output wire s_axi_rvalid,
    input wire s_axi_rready,
    output wire mdio_mdc,
    input wire mdio_mdio_i,
    output wire mdio_mdio_o,
    output wire mdio_mdio_t
);

// AXI-Lite. Accept address and data independently, one outstanding response.
reg aw_pending, w_pending, bvalid, rvalid;
reg [17:0] aw;
reg [31:0] wd, rdata;
reg [3:0] strb;
assign s_axi_awready = !aw_pending && !bvalid;
assign s_axi_wready = !w_pending && !bvalid;
assign s_axi_bvalid = bvalid;
assign s_axi_bresp = 0;
assign s_axi_arready = !rvalid;
assign s_axi_rvalid = rvalid;
assign s_axi_rdata = rdata;
assign s_axi_rresp = 0;
wire commit = aw_pending && w_pending;
wire [31:0] mask = {{8{strb[3]}},{8{strb[2]}},{8{strb[1]}},{8{strb[0]}}};
reg [31:0] rcw, tc, speed, mcfg, mwrite, addr_lo, addr_hi, filter;
reg [63:0] rx_count, tx_count;
assign rx_enable = rcw[28];
assign tx_enable = tc[28];

wire busy;
wire [15:0] mread;
wire mdio_start = commit && aw == 18'h504 && mask[11] && wd[11] && mcfg[6];
axi_ethernet_mac_mdio mdio_inst (
    .axis_clk(axis_clk),
    .s_axi_aresetn(s_axi_aresetn),
    .mdio_start(mdio_start),
    .wd(wd),
    .mcfg(mcfg),
    .mwrite(mwrite),
    .mread(mread),
    .busy(busy),
    .mdio_mdc(mdio_mdc),
    .mdio_mdio_i(mdio_mdio_i),
    .mdio_mdio_o(mdio_mdio_o),
    .mdio_mdio_t(mdio_mdio_t)
);

always @(posedge axis_clk) begin
    if (!s_axi_aresetn) begin
        aw_pending <= 0;
        w_pending <= 0;
        bvalid <= 0;
        rvalid <= 0;
        rcw <= 32'h10000000;
        tc <= 32'h10000000;
        speed <= 32'h80000000;
        mcfg <= 0;
        mwrite <= 0;
        addr_lo <= 0;
        addr_hi <= 0;
        filter <= 0;
        rx_count <= 0;
        tx_count <= 0;
    end else begin
        if (rx_good && !reset) rx_count <= rx_count + 1'b1;
        if (tx_good && !reset) tx_count <= tx_count + 1'b1;
        if (s_axi_awvalid && s_axi_awready) begin
            aw_pending <= 1;
            aw <= s_axi_awaddr;
        end
        if (s_axi_wvalid && s_axi_wready) begin
            w_pending <= 1;
            wd <= s_axi_wdata;
            strb <= s_axi_wstrb;
        end
        if (s_axi_bready) bvalid <= 0;
        if (commit) begin
            aw_pending <= 0;
            w_pending <= 0;
            bvalid <= 1;
            case (aw)
                'h404: rcw <= ((rcw & ~mask) | (wd & mask)) & 32'h7fffffff;
                'h408: tc <= ((tc & ~mask) | (wd & mask)) & 32'h7fffffff;
                'h410: speed <= (speed & ~mask) | (wd & mask);
                'h500: mcfg <= (mcfg & ~mask) | (wd & mask);
                'h508: mwrite <= (mwrite & ~mask) | (wd & mask);
                'h700: addr_lo <= (addr_lo & ~mask) | (wd & mask);
                'h704: addr_hi <= (addr_hi & ~mask) | (wd & mask);
                'h708: filter <= (filter & ~mask) | (wd & mask);
            endcase
        end
        if (s_axi_rready) rvalid <= 0;
        if (s_axi_arvalid && s_axi_arready) begin
            rvalid <= 1;
            case (s_axi_araddr)
                'h00c: rdata <= 32'h80;
                'h290: rdata <= rx_count[31:0];
                'h294: rdata <= rx_count[63:32];
                'h2d8: rdata <= tx_count[31:0];
                'h2dc: rdata <= tx_count[63:32];
                'h404: rdata <= rcw;
                'h408: rdata <= tc;
                'h410: rdata <= speed;
                'h500: rdata <= mcfg;
                'h504: rdata <= {24'd0,!busy,7'd0};
                'h508: rdata <= mwrite;
                'h50c: rdata <= {16'd0,mread};
                'h700: rdata <= addr_lo;
                'h704: rdata <= addr_hi;
                'h708: rdata <= filter;
                default: rdata <= 0;
            endcase
        end
    end
end
endmodule
