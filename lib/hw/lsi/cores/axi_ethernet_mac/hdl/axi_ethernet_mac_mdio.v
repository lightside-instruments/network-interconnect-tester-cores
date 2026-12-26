module axi_ethernet_mac_mdio (
    input wire axis_clk,
    input wire s_axi_aresetn,
    input wire mdio_start,
    input wire [31:0] wd,
    input wire [31:0] mcfg,
    input wire [31:0] mwrite,
    output reg [15:0] mread,
    output reg busy,
    output wire mdio_mdc,
    input wire mdio_mdio_i,
    output wire mdio_mdio_o,
    output wire mdio_mdio_t
);

// Clause 22 MDIO. Change data on falling edges, sample on rising edges.
// Bit 63 is the first preamble bit, bit 17 starts turnaround.
reg [63:0] serial;
reg [5:0] bit_index, divider;
reg reading, mdc;
assign mdio_mdc = mdc;
assign mdio_mdio_t = !busy || (reading && bit_index <= 17);
assign mdio_mdio_o = serial[63];
always @(posedge axis_clk) begin
    if (!s_axi_aresetn) begin
        mdc <= 0;
        busy <= 0;
        mread <= 0;
        serial <= ~64'd0;
        divider <= 0;
    end else if (!busy) begin
        if (mdio_start) begin
            busy <= 1;
            reading <= wd[15];
            bit_index <= 63;
            divider <= mcfg[5:0];
            serial <= {32'hffffffff,2'b01,wd[15:14],wd[28:24],wd[20:16],2'b10,mwrite[15:0]};
        end
    end else if (divider != 0) divider <= divider - 1'b1;
    else begin
        divider <= mcfg[5:0];
        mdc <= !mdc;
        if (!mdc) begin
            if (reading && bit_index < 16) mread <= {mread[14:0],mdio_mdio_i};
        end else begin
            serial <= {serial[62:0],1'b1};
            bit_index <= bit_index - 1'b1;
            if (bit_index == 0) busy <= 0;
        end
    end
end
endmodule
