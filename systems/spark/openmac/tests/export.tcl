if {![llength [get_projects -quiet]]} {open_project spark/spark.xpr}
if {[get_property top [get_filesets sources_1]] ne "spark_wrapper"} {error "Wrong synthesis top"}
generate_target all [get_files spark.bd]
write_hw_platform -fixed -force -file openmac-test.xsa
