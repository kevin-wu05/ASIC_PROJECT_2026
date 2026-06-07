# Regenerate implementation design-analysis report from the completed impl_1 run.

set script_file [file normalize [info script]]
set script_dir  [file dirname $script_file]
set repo_root   [file normalize [file join $script_dir ".."]]
set xpr_path    [file normalize [file join $repo_root ".." "VIVADO_PROJECT" "VIVADO_PROJECT.xpr"]]
set report_root [file normalize [file join $repo_root "vivado_reports"]]
set out_file    [file join $report_root "02_implementation" "design_analysis_impl.rpt"]

cd $repo_root
open_project $xpr_path
open_run impl_1 -name impl_result

set timing_paths [get_timing_paths -max_paths 100 -delay_type max]
if {[llength $timing_paths] > 0} {
    report_design_analysis -timing -logic_level_distribution -of_timing_paths $timing_paths -file $out_file
} else {
    set fp [open $out_file w]
    puts $fp "No timing paths returned by get_timing_paths."
    close $fp
}

close_project
exit 0
