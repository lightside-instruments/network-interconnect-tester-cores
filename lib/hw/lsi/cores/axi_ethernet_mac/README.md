# AXI Ethernet MAC

Vivado IP `lightside-instruments.com:ip:axi_ethernet_mac:1.0` connects
a Xilinx AXI DMA to an 8-bit GMII link. It supports 1 Gb/s full duplex.
The board design supplies the PHY or PCS/PMA and the two clocks.

## Build and test

With Vivado 2019.2 sourced, run `make` in this directory. Add the parent
IP repository to the Vivado catalog and instantiate the packaged core.

    create_bd_cell -type ip -vlnv lightside-instruments.com:ip:axi_ethernet_mac:1.0 mac_0

Use `make test` for Icarus Verilog loopback and `make synth` for standalone
synthesis targeting the XCZU3EG. The testbench exercises partial final words,
independent stream stalls, FCS errors, length limits, reset and MDIO.

| RTL file | Function |
| --- | --- |
| hdl/axi_ethernet_mac.v | MAC, asynchronous FIFOs, reset and enable crossings |
| hdl/axi_ethernet_mac_cpu_regs.v | AXI4-Lite registers and counters |
| hdl/axi_ethernet_mac_mdio.v | Clause 22 management interface |
| hdl/axi_ethernet_mac_rx_status.v | Frame staging and DMA receive status |

Connect the AXI DMA MM2S and CNTRL outputs to s_axis_txd and s_axis_txc.
Connect m_axis_rxd and m_axis_rxs to S2MM and STS. Enable scatter-gather,
control/status streams and status application length. Route each active-low
DMA reset output to its corresponding interface. Drive s_axi_aresetn from
the AXI peripheral reset. Tie clk_en high for continuous gigabit operation.

## Data path

* TXD carries 32-bit frame data with contiguous byte enables. The MAC inserts
  preamble, minimum-frame padding and FCS. TXC is drained independently.
  Both directions require software TCP/UDP checksums. The Spark device tree
  sets both offload properties to zero for the Xilinx 4.19 driver.
* RX uses the MAC's asynchronous frame FIFO and a 512-word staging RAM.
  Only 60–1518 bytes excluding FCS are delivered. A corrupt or oversized
  frame is discarded. RXD and RXS start together and can finish in either
  order. The next frame waits for both transfers to complete.
* RXS emits six words. The flag is 0x50000000, APP0 through APP3 are zero
  and APP4 contains the actual byte count excluding FCS. The DMA uses
  C_SG_USE_STSAPP_LENGTH and the driver reads APP4. No other metadata is supplied.
* The 100 MHz AXI-Lite and stream interfaces share axis_clk. Both GMII
  directions use the 125 MHz gtx_clk. Either DMA direction's
  reset flushes the whole packet path. Traffic can be lost during reset
  or extended DMA stalls.

## Register compatibility

This is a subset for the existing axienet driver. Fixed 1 Gb/s full duplex,
MTU 1500. Checksum offload, pause control, hardware address filtering, MAC
interrupts, jumbo frames and speed changes are unsupported. DMA interrupts
are unchanged. All valid frames reach the host irrespective of destination
address, as with a MAC with filtering disabled.

| Offset | Behavior |
| --- | --- |
| 0x00c | Fixed MGT-ready indication |
| 0x290/294 | Frames accepted into the RX FIFO, low/high |
| 0x2d8/2dc | Frames accepted into the TX FIFO, low/high |
| 0x404/408 | RX/TX enable in bit 28. Bit 31 reads zero |
| 0x410 | Speed register readback only |
| 0x500/504/508/50c | Clause 22 MDIO setup, command/ready, write and read |
| 0x700/704/708 | Address and filter readback only |

Other registers read zero and ignore writes. Counters measure FIFO acceptance. The PHY and Linux driver still require board testing.

## Sources

The RTL and MIT license in `hdl/vendor/` and the FIFO timing constraints in
`constraints/axis_async_fifo.tcl` come
from [verilog-ethernet](https://github.com/alexforencich/verilog-ethernet/tree/77320a9471d19c7dd383914bc049e02d9f4f1ffb),
including its bundled lib/axis. Local changes in eth_mac_1g_fifo.v drive
the RX byte lane valid during width conversion and size unused ID and
destination constants explicitly. Trailing spaces in vendor comments were stripped. See AMD PG021 and PG138 for the descriptor
and Ethernet stream layouts.
