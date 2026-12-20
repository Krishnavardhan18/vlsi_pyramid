# Vivado non-project synthesis. Called by scripts/Makefile, which sets:
#   RTL_FILES TOP PART WIDTH PERIOD XDC      (environment)
# Outputs go to the current directory.
foreach v {RTL_FILES TOP PART WIDTH PERIOD XDC} {
    if {![info exists ::env($v)]} { puts "ERROR: $v is not set; run this through make"; exit 1 }
    set $v $::env($v)
}

# 1. Read sources. -sv because alu.v uses SystemVerilog syntax.
read_verilog -sv {*}$RTL_FILES
read_xdc -unmanaged $XDC

# 2. Synthesize. out_of_context: the ALU is a block inside a larger chip,
#    so do not add I/O pad buffers to its ports.
synth_design -top $TOP -part $PART -generic WIDTH=$WIDTH -mode out_of_context

# 3. Reports
report_utilization    -file utilization.rpt
report_timing_summary -file timing_summary.rpt
report_timing -max_paths 5 -file timing_paths.rpt
check_timing  -file check_timing.rpt

# 4. Outputs: checkpoint (reopen in the GUI) and netlist (gate-level simulation)
write_checkpoint -force ${TOP}.dcp
write_verilog    -force -mode funcsim ${TOP}_netlist.v

# 5. Checks and one-line summary
set latches [llength [get_cells -hier -quiet -filter {REF_NAME =~ LD*}]]
set luts    [llength [get_cells -hier -quiet -filter {REF_NAME =~ LUT*}]]
set carry   [llength [get_cells -hier -quiet -filter {REF_NAME =~ CARRY*}]]
set path    [get_timing_paths -max_paths 1]
if {$path eq ""} { puts "ERROR: no timing path found"; exit 1 }
set slack   [get_property SLACK $path]
set delay   [get_property DATAPATH_DELAY $path]
set levels  [get_property LOGIC_LEVELS $path]
set met     [expr {$slack >= 0 ? "MET" : "VIOLATED"}]
set line [format "WIDTH=%-3s LUT_cells=%-4d CARRY=%-3d latches=%d delay=%.3fns levels=%d slack=%.3fns @%sns timing=%s" \
              $WIDTH $luts $carry $latches $delay $levels $slack $PERIOD $met]
set f [open summary.txt w]; puts $f $line; close $f
puts "SYNTH_SUMMARY $line"

if {$latches > 0} { puts "ERROR: latches inferred in a combinational block"; exit 1 }
exit 0
