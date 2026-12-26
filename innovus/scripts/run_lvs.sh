#!/usr/bin/env bash
set -euo pipefail
layout=$(realpath -e "$1")
reference=$(realpath -e "$2")
cdl="$PDK_DIR/gsclib045_svt_v4.8/gsclib045/cdl/gsclib045.cdl"
deck="$PDK_DIR/gpdk045_v_6_0/pvs/pvlLVS.rul"
mkdir "$3"
cd "$3"
pegasus -lvs -run_dir . -ui_data -top_cell bcd_counter \
    -source_top_cell bcd_counter -source_verilog "$reference" \
    -source_cdl "$cdl" -gds "$layout" "$deck" > run.log 2>&1
grep -E 'Run Result|Extraction Run Summary|Pegasus finished' run.log
grep -Eq 'Run Result[[:space:]]*:[[:space:]]*MATCH[[:space:]]' run.log
