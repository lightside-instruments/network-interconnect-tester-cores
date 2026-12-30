# SPDX-License-Identifier: BSD-2-Clause
"""ethernet4pizero SPI and interrupt wiring for orangecrab4pi 1.2."""

from types import SimpleNamespace

from migen import Signal
from migen.genlib.cdc import MultiReg
from litex.build.generic_platform import IOStandard, Pins, Subsignal
from litex.gen import LiteXModule
from litex.soc.cores.spi import SPIMaster


class EthernetInterrupt(LiteXModule):
    def __init__(self, int_n):
        irq_active = Signal()
        irq_previous = Signal()
        self.specials += MultiReg(~int_n, irq_active)
        self.sync += irq_previous.eq(irq_active)
        # The ENC28J60 driver handles the interrupt in a workqueue. Send one
        # PLIC request per assertion instead of repeatedly requesting service.
        irq = Signal()
        self.comb += irq.eq(irq_active & ~irq_previous)
        self.ev = SimpleNamespace(irq=irq)


def add_ethernet4pizero(soc):
    soc.platform.add_extension([
        ("ethernet_spi", 0, Subsignal("clk", Pins("R17")),
         Subsignal("mosi", Pins("N16")), Subsignal("miso", Pins("N15")),
         Subsignal("cs_n", Pins("B9")), IOStandard("LVCMOS33")),
        ("ethernet_int_n", 0, Pins("C8"), IOStandard("LVCMOS33")),
    ])
    soc.ethernet_spi = SPIMaster(soc.platform.request("ethernet_spi"),
                                 data_width=8, sys_clk_freq=soc.sys_clk_freq,
                                 spi_clk_freq=10e6)
    soc.ethernet_int = EthernetInterrupt(soc.platform.request("ethernet_int_n"))
    soc.irq.add("ethernet_int")


def add_ethernet4pizero_dts(dts, csr):
    base = csr["csr_bases"]["ethernet_spi"]
    irq = csr["constants"]["ethernet_int_interrupt"]
    return dts + f"""
&{{/soc}} {{
    spi@{base:x} {{
        compatible = "litex,spi-master";
        reg = <0x{base:x} 0x18>;
        #address-cells = <1>;
        #size-cells = <0>;

        ethernet@0 {{
            compatible = "microchip,enc28j60";
            reg = <0>;
            spi-max-frequency = <10000000>;
            interrupt-parent = <&intc0>;
            interrupts = <{irq}>;
        }};
    }};
}};
"""
