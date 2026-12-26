# Run in a fresh Genus Legacy session.
source [file join [file dirname [file normalize [info script]]] gp45_inputs.tcl]
gp45_require_files [list $gp45_slow_lib $gp45_rtl $gp45_sdc]

set syn_dir [file dirname $gp45_netlist]
file mkdir $syn_dir

set_attribute library [list $gp45_slow_lib] /
read_hdl $gp45_rtl
elaborate bcd_counter
read_sdc $gp45_sdc

set_attribute syn_generic_effort high /
set_attribute syn_map_effort high /
set_attribute syn_opt_effort high /
syn_generic
syn_map
syn_opt

report_area > [file join $syn_dir area.rpt]
report_timing > [file join $syn_dir timing.rpt]
write_hdl > $gp45_netlist
puts "GPDK045 mapped netlist: $gp45_netlist"
