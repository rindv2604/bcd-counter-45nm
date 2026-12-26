# Run in a fresh Innovus 23.3 Legacy session.
# BCD_GPDK045_STOP_AFTER_PG=1 stops after place, sroute and the first PG reports.
set script_dir [file dirname [file normalize [info script]]]
source [file join $script_dir gp45_inputs.tcl]
gp45_require_files [list $gp45_tech_lef $gp45_cell_lef $gp45_netlist $gp45_slow_lib $gp45_fast_lib $gp45_qrc $gp45_sdc]

set netlist_input [open $gp45_netlist r]
set netlist_text [read $netlist_input]
close $netlist_input
if {![regexp {\mmodule[[:space:]]+bcd_counter\M} $netlist_text] ||
    [regexp {\m(sg13g2_|sky130_)} $netlist_text]} {
    error "Expected the GPDK045-mapped netlist from genus_gpdk045.tcl: $gp45_netlist"
}

set stamp [clock format [clock seconds] -format %Y%m%d_%H%M%S]
set run_dir [file join $gp45_project innovus_out bcd_gpdk045_compact_${stamp}_[pid]]
file mkdir $run_dir
puts "GPDK045 output directory: $run_dir"

proc gp45_check_pdn {run_dir stage} {
    set clean 1
    foreach net {VDD VSS} {
        set report [file join $run_dir ${stage}_${net}.conn.rpt]
        puts "=== GPDK045 PG check: $stage $net ==="
        verifyConnectivity -type special -nets [list $net] -report $report
        set report_file [open $report r]
        set report_text [read $report_file]
        close $report_file
        if {![regexp -nocase {found no problems or warnings} $report_text]} {
            set clean 0
        }
    }
    return $clean
}

proc gp45_route_pdn {} {
    sroute -connect {corePin floatingStripe} -nets {VDD VSS} \
        -corePinTarget {ring stripe} -floatingStripeTarget {ring stripe followpin} \
        -allowJogging 1 -allowLayerChange 1 \
        -layerChangeRange {Metal1 Metal10} \
        -crossoverViaLayerRange {Metal1 Metal10} \
        -targetViaLayerRange {Metal1 Metal10}
}

# 1. Import a fresh design mapped to GPDK045.
set init_top_cell bcd_counter
set init_verilog $gp45_netlist
set init_lef_file [list $gp45_tech_lef $gp45_cell_lef]
set init_mmmc_file [file join $script_dir gp45_mmmc.tcl]
set init_pwr_net {VDD}
set init_gnd_net {VSS}
init_design

setDesignMode -process 45
setDesignMode -bottomRoutingLayer Metal1 -topRoutingLayer Metal9
# CoreSite is 0.20 um wide and 1.71 um high. Target 50 sites by four rows.
floorPlan -site CoreSite -s 10.00 6.84 3.00 3.00 3.00 3.00
puts "GPDK045 core box: [dbGet top.fPlan.coreBox]"
puts "GPDK045 die box: [dbGet top.fPlan.box]"

setPinAssignMode -pinEditInBatch true
editPin -layer Metal3 -pin {clk rst} -side LEFT -spreadType SIDE
editPin -layer Metal3 -pin {q3 q2 q1 q0} -side RIGHT -spreadType SIDE
setPinAssignMode -pinEditInBatch false
saveDesign [file join $run_dir 01_floorplan.enc]

# 2. PG rings and stripes use the thick GPDK045 top metals.
# gsclib045 uses VDD/VSS power pins and has no dedicated tap/endcap masters.
globalNetConnect VDD -type pgpin -pin VDD -inst *
globalNetConnect VSS -type pgpin -pin VSS -inst *
setAddRingMode -stacked_via_bottom_layer Metal10 -stacked_via_top_layer Metal11
addRing -nets {VDD VSS} -type core_rings -follow core \
    -layer {top Metal11 bottom Metal11 left Metal10 right Metal10} \
    -width 0.70 -spacing 0.40 -offset 0.60
setAddStripeMode -stacked_via_bottom_layer Metal1 -stacked_via_top_layer Metal11
addStripe -nets {VDD VSS} -layer Metal10 -direction vertical \
    -width 0.30 -spacing 0.40 -start_from left -start_offset 2.0 \
    -set_to_set_distance 5.0 -number_of_sets 2
saveDesign [file join $run_dir 02_pdn_grid.enc]

# 3. Placement and first PG check.
place_opt_design
set place_status [checkPlace]
if {$place_status eq "1"} {
    saveDesign [file join $run_dir 03_place.enc]
    error "Placement violations. Inspect 03_place.enc in $run_dir."
}
gp45_route_pdn
saveDesign [file join $run_dir 03_place.enc]
if {![gp45_check_pdn $run_dir 03_place]} {
    error "PG connectivity failed after placement. Inspect the 03_place reports in $run_dir."
}

if {[info exists ::env(BCD_GPDK045_STOP_AFTER_PG)] && $::env(BCD_GPDK045_STOP_AFTER_PG) eq "1"} {
    puts "GPDK045 trial stopped after placement and PG verification: $run_dir"
} else {
    # 4. CTS for the PODv2 flow used in the BCD project.
    create_ccopt_clock_tree_spec
    clock_opt_design
    set place_status [checkPlace]
    saveDesign [file join $run_dir 04_cts.enc]
    if {$place_status eq "1"} {
        error "Placement violations after CTS. Inspect 04_cts.enc."
    }
    gp45_check_pdn $run_dir 04_cts

    # 5. Filler, route and physical verification.
    addFiller -cell {FILL16 FILL8 FILL4 FILL2 FILL1} -prefix FILL
    gp45_route_pdn
    set place_status [checkPlace]
    saveDesign [file join $run_dir 05_fill.enc]
    if {$place_status eq "1"} {
        error "Placement violations after filler. Inspect 05_fill.enc."
    }
    if {![gp45_check_pdn $run_dir 05_fill]} {
        error "PG connectivity failed before signal routing. Inspect the 05_fill reports in $run_dir."
    }

    routeDesign
    saveDesign [file join $run_dir 06_route.enc]
    gp45_check_pdn $run_dir 06_route
    verifyConnectivity -type all -report [file join $run_dir 06_route_all.conn.rpt]
    verify_drc -report [file join $run_dir 06_route_drc.rpt]

    defOut -floorplan -netlist -routing [file join $run_dir bcd_gpdk045.def]
    saveNetlist [file join $run_dir bcd_gpdk045_powered.v] -phys -includePowerGround -includePhysicalInst

    # 6. Post-route timing with the loaded GPDK045 RC corner.
    setAnalysisMode -analysisType onChipVariation -cppr both
    timeDesign -postRoute -outDir [file join $run_dir postRoute_setup]
    timeDesign -postRoute -hold -outDir [file join $run_dir postRoute_hold]
    puts "GPDK045 reports and checkpoints: $run_dir"
}

