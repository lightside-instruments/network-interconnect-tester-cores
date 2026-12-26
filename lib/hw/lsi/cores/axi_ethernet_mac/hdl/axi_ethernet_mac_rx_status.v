module axi_ethernet_mac_rx_status (
    input wire axis_clk,
    input wire reset,
    input wire [31:0] data,
    input wire [3:0] keep,
    input wire valid,
    input wire last,
    output wire ready,
    output wire [31:0] m_axis_rxd_tdata,
    output wire [3:0] m_axis_rxd_tkeep,
    output wire m_axis_rxd_tvalid,
    input wire m_axis_rxd_tready,
    output wire m_axis_rxd_tlast,
    output wire [31:0] m_axis_rxs_tdata,
    output wire [3:0] m_axis_rxs_tkeep,
    output wire m_axis_rxs_tvalid,
    input wire m_axis_rxs_tready,
    output wire m_axis_rxs_tlast
);

// Store one complete frame so neither DMA stream has to wait for the
// other stream's READY. The MAC FIFO removes FCS and drops bad frames.
reg [31:0] frame[0:511];
reg [8:0] wr, rd, final_word;
reg [3:0] final_keep;
reg [15:0] length;
reg [2:0] status_word;
reg dropping, sending, reporting;
reg [31:0] rd_data;
wire [15:0] bytes = {5'd0,wr,2'b00} + keep[0]+keep[1]+keep[2]+keep[3];
assign ready = !reset && !sending && !reporting;
assign m_axis_rxd_tvalid = sending && !reset;
assign m_axis_rxd_tdata = rd_data;
assign m_axis_rxd_tlast = rd == final_word;
assign m_axis_rxd_tkeep = m_axis_rxd_tlast ? final_keep : 4'hf;
assign m_axis_rxs_tvalid = reporting && !reset;
assign m_axis_rxs_tkeep = 4'hf;
assign m_axis_rxs_tlast = status_word == 5;
assign m_axis_rxs_tdata = status_word == 0 ? 32'h50000000 :
                          status_word == 5 ? {16'd0,length} : 32'd0;
wire advance = sending && m_axis_rxd_tready;
wire [8:0] next_rd = rd + 1'b1;
always @(posedge axis_clk) begin
    if (valid && ready && !dropping) frame[wr] <= data;
    rd_data <= frame[advance ? next_rd : rd];
    if (reset) begin
        wr <= 0;
        rd <= 0;
        dropping <= 0;
        sending <= 0;
        reporting <= 0;
        status_word <= 0;
    end else begin
        if (valid && ready) begin
            if (last) begin
                wr <= 0;
                dropping <= 0;
                final_word <= wr;
                final_keep <= keep;
                length <= bytes;
                if (!dropping && bytes >= 60 && bytes <= 1518) begin
                    sending <= 1;
                    reporting <= 1;
                end
            end else if (wr == 511) dropping <= 1;
            else wr <= wr + 1'b1;
        end
        if (advance) begin
            rd <= m_axis_rxd_tlast ? 0 : next_rd;
            if (m_axis_rxd_tlast) sending <= 0;
        end
        if (reporting && m_axis_rxs_tready) begin
            status_word <= status_word + 1'b1;
            if (m_axis_rxs_tlast) begin
                status_word <= 0;
                reporting <= 0;
            end
        end
    end
end
endmodule
