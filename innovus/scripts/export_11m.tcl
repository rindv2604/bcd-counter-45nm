set pdk $::env(PDK_DIR)
set tech "$pdk/gpdk045_v_6_0/soce/streamOut.map"
set cells "$pdk/gsclib045_svt_v4.8/gsclib045/gds/gsclib045.gds"
set mapping [open $tech r]
set original [read $mapping]
close $mapping
set output [open bcd_11m.map w]
puts $output $original
foreach {layer number} {Via9 151 Metal10 152 Via10 161 Metal11 162} {
    if {[regexp -line "^$layer\\s" $original]} {
        error "Expected the nine-metal stream map. Check existing $layer entries."
    }
    if {[string match Via* $layer]} {
        set purposes {VIA VIAFILL FILL}
    } else {
        set purposes {NET SPNET PIN LEFPIN FILL VIA VIAFILL LEFOBS}
    }
    foreach purpose $purposes {
        puts $output "$layer $purpose $number 0"
    }
}
close $output
source $::env(ROUTE_ENC)
streamOut bcd_counter.gds -mapFile bcd_11m.map -merge [list $cells] -libName DesignLib -units 2000 -mode ALL
saveNetlist bcd_counter.v -includePowerGround -excludeLeafCell
exit
