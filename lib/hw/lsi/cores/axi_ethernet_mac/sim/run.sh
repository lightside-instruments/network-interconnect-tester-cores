#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
bin=$(mktemp)
trap 'rm -f "$bin"' EXIT
iverilog -g2012 -s tb -o "$bin" sim/tb.v hdl/*.v hdl/vendor/*.v
vvp "$bin"
