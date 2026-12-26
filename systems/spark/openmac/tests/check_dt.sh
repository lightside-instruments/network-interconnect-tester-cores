#!/bin/bash
set -euo pipefail
# Combine the XSA-generated tree and Spark networking fragment only.
dts=$(realpath "$1")
cd "$(dirname "$0")/../.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cat "$dts/system-top.dts" petalinux/src/ports-0123-axieth/project-spec/meta-user/recipes-bsp/device-tree/files/port-config.dtsi |
    cpp -nostdinc -undef -x assembler-with-cpp -I "$dts" - |
    dtc -q -I dts -O dtb -o "$out/tree"
for pair in a000:a00c a004:a00d a008:a00e; do
    mac=/amba_pl@0/axi_ethernet_mac@${pair%:*}0000
    dma=/amba_pl@0/dma@${pair#*:}0000
    [[ $(fdtget "$out/tree" "$mac" compatible) == "lsi,axi-ethernet-mac-1.0 xlnx,axi-ethernet-1.00.a" ]]
    [[ $(fdtget "$out/tree" "$dma" compatible) == xlnx,eth-dma ]]
    [[ $(fdtget -t bu "$out/tree" "$dma" xlnx,addrwidth) == 32 ]]
    [[ $(fdtget "$out/tree" "$mac" axistream-connected) == $(fdtget "$out/tree" "$dma" phandle) ]]
    [[ $(fdtget "$out/tree" "$mac" phy-handle) == $(fdtget "$out/tree" "$mac/mdio/phy@1" phandle) ]]
    for dir in rx tx; do
        [[ $(fdtget "$out/tree" "$mac" xlnx,"${dir}"csum) == 0 ]]
    done
    echo "PASS $mac with $dma"
done
