.PHONY: all test synth clean
all:
	vivado -mode batch -source axi_ethernet_mac.tcl
test:
	./sim/run.sh
synth:
	vivado -mode batch -source sim/synth.tcl
clean:
	rm -rf synth ip_user_files component.xml xgui .Xil vivado*.jou vivado*.log mac_util.rpt mac_timing.rpt
