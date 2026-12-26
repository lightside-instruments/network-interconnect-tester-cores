# Run from systems/spark using Xilinx SDK 2019.2 xsct -nodisp with the cached DT generator in dtg/.
hsi open_hw_design openmac-test.xsa
hsi set_repo_path [file normalize dtg]
hsi create_sw_design device-tree -os device_tree -proc psu_cortexa53_0
hsi generate_target -dir test-dts
