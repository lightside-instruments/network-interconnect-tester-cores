# Package from this directory using Vivado 2019.2.
set design axi_ethernet_mac
create_project -name $design -force -dir ./synth -part xczu3eg-sbva484-1-e -ip
set_property top $design [current_fileset]
read_verilog [glob hdl/*.v hdl/vendor/*.v]
add_files -fileset constrs_1 -norecurse constraints/axis_async_fifo.tcl
set_property USED_IN_SYNTHESIS false [get_files axis_async_fifo.tcl]
set_property PROCESSING_ORDER LATE [get_files axis_async_fifo.tcl]
update_compile_order -fileset sources_1
ipx::package_project
set core [ipx::current_core]
set_property name $design $core
set_property library ip $core
set_property vendor lightside-instruments.com $core
set_property vendor_display_name {Lightside Instruments AS} $core
set_property taxonomy {{/lsi/generic}} $core
set_property version 1.0 $core
set_property display_name {AXI Ethernet MAC} $core
set_property description {1G GMII MAC with AXI DMA control and status streams and Clause 22 MDIO} $core
# FIFO timing constraints apply to implementation only.
set sim_files [ipx::get_file_groups xilinx_anylanguagebehavioralsimulation -of_objects $core]
foreach constraint [ipx::get_files -of_objects $sim_files -filter {NAME =~ *axis_async_fifo.tcl}] {
    ipx::remove_file [get_property NAME $constraint] $sim_files
}
ipx::create_xgui_files $core
ipx::update_checksums $core
ipx::check_integrity $core
ipx::save_core $core
close_project
