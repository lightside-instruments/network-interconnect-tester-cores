# Spark Ethernet integration

The Spark design for Ultra96 V2 in release 0.67 uses three instances of the
[LSI AXI Ethernet MAC](../../../lib/hw/lsi/cores/axi_ethernet_mac/README.md)
with the original AXI DMA, GMII multiplexers, PCS/PMA and traffic cores.
The device tree in petalinux/src/ports-0123-axieth binds the 4.19 axienet
driver and disables TX and RX checksum offload.

| Port | AXI-Lite base | DMA base | PCS group / lane |
| --- | --- | --- | --- |
| 0 | 0xa0000000 | 0xa00c0000 | 0_1 / 0 |
| 1 | 0xa0040000 | 0xa00d0000 | 0_1 / 1 |
| 4 | 0xa0080000 | 0xa00e0000 | 3_4_5_rx_4_tx / 1 |

## Spark 0.67 boot files

The Ultra96 V2 board test used the 0.67 pair of `BOOT.BIN` and `image.ub`
with the 0.60 ext4 root filesystem on the second SD partition. Preserve the
existing card image before replacing both files on the FAT boot partition.
The kernel selects `/dev/mmcblk0p2` as its root device.

On the target, check the device tree for the management interface (ETH4 SFP
on the tested unit).

    tr '\0' '\n' < /sys/class/net/eth2/device/of_node/compatible

Expect `lsi,axi-ethernet-mac-1.0` followed by `xlnx,axi-ethernet-1.00.a`.
The second string lets the existing axienet driver bind. This check identifies
the device tree. The MAC has no independent hardware ID register.

The routed design missed timing constraints (worst setup slack −6.402 ns).
The board test confirms boot and basic operation. Validate timing and
sustained traffic before relying on measurements.

## Build and validation

For a full build, start in a fresh tree. Source the 2019.2 PetaLinux and Vivado settings and run
`bash -e build.sh` from the repository root. Existing PetaLinux output
directories cause the original build script to skip configuration steps.
Keep the old boot files separate. Boot the new BOOT.BIN and image.ub together.

After project generation run this in systems/spark to verify wiring and addresses.

    python3 openmac/tests/check_bd.py spark/spark.srcs/sources_1/bd/spark/spark.bd

To test hardware handoff without implementation, package the project IP cores,
including axi_ethernet_mac. Run the following from a fresh systems/spark directory.

    vivado -mode batch -source openmac/tests/validate.tcl -tclargs 2

The system simulation checks generator-to-PCS loopback and the RX counter.
It does not run Linux or validate DDR descriptor transfers. On hardware check
the three axienet probes, MDIO link status, checksum settings, bidirectional
ARP, ping and sustained traffic with the muxes set to 0. Check DMA errors,
frame lengths and recovery across interface down/up before using for measurements.

## Device tree check

With the 2019.2 Xilinx device-tree generator checked out as dtg/ under
systems/spark (tested at a8b39cf), run these commands from systems/spark.

    xsct -nodisp openmac/tests/dtg.tcl
    openmac/tests/check_dt.sh test-dts

The second command needs cpp, dtc and fdtget. It compiles the generated
hardware tree with port-config.dtsi, checks MAC and DMA bindings, PHY
handles, address width and disabled checksum offload. It does not substitute
for compiling the complete PetaLinux board configuration.
