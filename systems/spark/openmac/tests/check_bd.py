"""Audit Vivado 2019.2's saved Spark block design after generation."""
import json
import sys

with open(sys.argv[1]) as f:
    design = json.load(f)["design"]
segments = design["addressing"]["/zynq_ultra_ps_e_0"]["address_spaces"]["Data"]["segments"]
addresses = {s["address_block"].split("/")[1]: int(s["offset"], 16)
             for s in segments.values()}
nets = [set(n["ports"]) for n in design["nets"].values()]
buses = [set(n["interface_ports"]) for n in design["interface_nets"].values()]
for i, port in enumerate((0, 1, 4)):
    mac = "axi_ethernet_%d" % port
    dma = mac + "_dma"
    assert design["components"][mac]["vlnv"] == "lightside-instruments.com:ip:axi_ethernet_mac:1.0", mac
    assert addresses[mac] == 0xa0000000 + i * 0x40000
    assert addresses[dma] == 0xa00c0000 + i * 0x10000
    for a, b in (("s_axis_txd", "M_AXIS_MM2S"), ("s_axis_txc", "M_AXIS_CNTRL"),
                 ("m_axis_rxd", "S_AXIS_S2MM"), ("m_axis_rxs", "S_AXIS_STS")):
        assert {mac + "/" + a, dma + "/" + b} in buses
    pcs = "eth_pcs_pma_0_1" if port < 2 else "eth_pcs_pma_3_4_5_rx_4_tx"
    lane = min(port, 1)
    assert {mac + "/mdio", pcs + "/mdio_pcs_pma_%d" % lane} in buses
    for a, b in (("axis_clk", "zynq_ultra_ps_e_0/pl_clk0"),
                 ("gtx_clk", "eth_pcs_pma_shared/clk125_out"),
                 ("s_axi_aresetn", "rst_ps8_0_100M/peripheral_aresetn"),
                 ("gmii_rxd", pcs + "/gmii_rxd_%d" % lane),
                 ("gmii_txd", "gmii_mux_%d/gmii_in_0_txd" % port)):
        assert any({mac + "/" + a, b} <= n for n in nets), (port, a)
    print("PASS port", port, hex(addresses[mac]), hex(addresses[dma]))
