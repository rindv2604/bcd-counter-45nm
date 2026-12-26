# Slow/setup and fast/hold views from the GPDK045 course kit.
source [file join [file dirname [file normalize [info script]]] gp45_inputs.tcl]
gp45_require_files [list $gp45_slow_lib $gp45_fast_lib $gp45_qrc $gp45_sdc]

create_library_set -name gp45_slow -timing [list $gp45_slow_lib]
create_library_set -name gp45_fast -timing [list $gp45_fast_lib]
create_rc_corner -name gp45_rc -qx_tech_file $gp45_qrc

create_delay_corner -name gp45_setup_delay -library_set gp45_slow -rc_corner gp45_rc
create_delay_corner -name gp45_hold_delay -library_set gp45_fast -rc_corner gp45_rc
create_constraint_mode -name gp45_functional -sdc_files [list $gp45_sdc]
create_analysis_view -name gp45_setup -constraint_mode gp45_functional -delay_corner gp45_setup_delay
create_analysis_view -name gp45_hold -constraint_mode gp45_functional -delay_corner gp45_hold_delay
set_analysis_view -setup {gp45_setup} -hold {gp45_hold}
