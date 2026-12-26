# Use the root of the Cadence GPDK045 training kit.
set gp45_project [file normalize [file join [file dirname [info script]] ..]]
if {[info exists ::env(GPDK045_ROOT)] && $::env(GPDK045_ROOT) ne ""} {
    set gp45_kit [file normalize $::env(GPDK045_ROOT)]
} else {
    set gp45_kit [file join $gp45_project counter_design_database_45nm]
}
set gp45_slow_lib [file join $gp45_kit lib slow_vdd1v0_basicCells.lib]
set gp45_fast_lib [file join $gp45_kit lib fast_vdd1v0_basicCells.lib]
set gp45_tech_lef [file join $gp45_kit lef gsclib045_tech.lef]
set gp45_cell_lef [file join $gp45_kit lef gsclib045_macro.lef]
set gp45_qrc [file join $gp45_kit QRC_Tech gpdk045.tch]
set gp45_rtl [file join $gp45_project rtl bcd_counter.v]
set gp45_sdc [file join $gp45_project constraints bcd_counter.sdc]
set gp45_netlist [file join $gp45_project genus_out bcd_counter_gpdk045.v]

proc gp45_require_files {paths} {
    foreach path $paths {
        if {![file isfile $path] || ![file readable $path]} {
            error "Missing input: $path. If a PDK input is missing, check GPDK045_ROOT."
        }
    }
}
