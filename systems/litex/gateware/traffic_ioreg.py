"""Describe the LiteX traffic core and TX selector registers in the device tree."""

import re
from pathlib import Path


def add_tester_ioreg_dts(dts, csr):
    cores = Path(__file__).resolve().parents[3] / "lib/hw/lsi/cores"
    if "config_csr_ordering_big" not in csr["constants"]:
        raise ValueError("Traffic register mapping requires MSW-first LiteX CSRs")

    nodes = []
    for core in ("traffic_generator_gmii", "traffic_analyzer_gmii"):
        definitions = (cores / core / "hdl" / f"{core}_cpu_regs_defines.v").read_text()
        offsets = re.findall(r"`define\s+REG_(\w+)_ADDR\s+32'h([0-9a-fA-F]+)", definitions)
        widths = dict(re.findall(r"`define\s+REG_(\w+)_WIDTH\s+(\d+)", definitions))
        registers = csr["csr_registers"]
        prefix = f"crg_{core}_0_"
        base = registers[prefix + "id"]["addr"]
        mapping = []
        for name, offset in offsets:
            register = registers[prefix + name.lower()]
            words = int(widths[name]) // 32
            if register["size"] != words:
                raise ValueError(f"Unexpected LiteX register width for {core}.{name}")
            for word in range(words):
                logical = int(offset, 16) + 4 * word
                physical = register["addr"] - base + 4 * word
                mapping.append((logical, physical))

        size = max(physical for _, physical in mapping) + 4
        cells = ",\n                         ".join(
            f"<0x{logical:x} 0x{physical:x}>" for logical, physical in mapping
        )
        nodes.append(f"""    {core}@{base:x} {{
        reg = <0x{base:x} 0x{size:x}>;
        lsi,register-offsets = {cells};
    }};""")
    selector = csr["csr_registers"]["ethphy_select"]["addr"]
    nodes.append(f"""    orangecrab_tx_mux@{selector:x} {{
        compatible = "lsi,orangecrab-tx-mux";
        reg = <0x{selector:x} 0x4>;
    }};""")
    return dts + "\n&{/soc} {\n" + "\n".join(nodes) + "\n};\n"
