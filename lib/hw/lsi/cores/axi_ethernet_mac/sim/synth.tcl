read_verilog [glob hdl/*.v hdl/vendor/*.v]
synth_design -mode out_of_context -top axi_ethernet_mac -part xczu3eg-sbva484-1-e
create_clock -period 10 [get_ports axis_clk]
create_clock -period 8 [get_ports gtx_clk]
source constraints/axis_async_fifo.tcl
report_utilization -file mac_util.rpt
report_timing_summary -file mac_timing.rpt
