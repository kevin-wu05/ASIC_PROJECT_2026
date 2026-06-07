# Non-simulation Vivado full flow for ASIC_PROJECT_2026.
# Run from repository root:
#   vivado -mode batch -source scripts/run_vivado_full_flow.tcl

set script_file [file normalize [info script]]
set script_dir  [file dirname $script_file]
set repo_root   [file normalize [file join $script_dir ".."]]
set xpr_path    [file normalize [file join $repo_root ".." "VIVADO_PROJECT" "VIVADO_PROJECT.xpr"]]
set report_root [file normalize [file join $repo_root "vivado_reports"]]

set jobs 8

proc ensure_dir {path} {
    if {![file exists $path]} {
        file mkdir $path
    }
}

proc banner {msg} {
    puts ""
    puts "============================================================"
    puts $msg
    puts "============================================================"
}

proc write_text_file {path text} {
    set fp [open $path w]
    puts $fp $text
    close $fp
}

proc safe_report {cmd out_file} {
    set full_cmd "$cmd -file \"$out_file\""
    puts "REPORT: $full_cmd"
    if {[catch {eval $full_cmd} err]} {
        set fp [open $out_file w]
        puts $fp "Report command failed:"
        puts $fp $full_cmd
        puts $fp ""
        puts $fp $err
        close $fp
        puts "WARNING: report failed: $out_file"
        puts "WARNING: $err"
    }
}

proc copy_matching_files {src_dir dst_dir patterns} {
    ensure_dir $dst_dir
    if {![file exists $src_dir]} {
        return
    }
    foreach pattern $patterns {
        foreach src [glob -nocomplain -directory $src_dir $pattern] {
            if {[file isfile $src]} {
                set dst [file join $dst_dir [file tail $src]]
                file copy -force $src $dst
            }
        }
    }
}

ensure_dir $report_root
ensure_dir [file join $report_root "00_project"]
ensure_dir [file join $report_root "01_synthesis"]
ensure_dir [file join $report_root "02_implementation"]
ensure_dir [file join $report_root "03_bitstream"]
ensure_dir [file join $report_root "04_run_artifacts"]
ensure_dir [file join $report_root "logs"]

set start_time [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
banner "Vivado non-simulation full flow start"
puts "Repository root : $repo_root"
puts "Vivado project  : $xpr_path"
puts "Report root     : $report_root"
puts "Jobs            : $jobs"
puts "Start time      : $start_time"

if {![file exists $xpr_path]} {
    error "Vivado project not found: $xpr_path"
}

cd $repo_root
open_project $xpr_path

set_param general.maxThreads $jobs

set proj_dir [file dirname $xpr_path]
set proj_base [file rootname [file tail $xpr_path]]
set synth_run synth_1
set impl_run  impl_1
set synth_dir [file join $proj_dir "${proj_base}.runs" $synth_run]
set impl_dir  [file join $proj_dir "${proj_base}.runs" $impl_run]

banner "Project snapshot"
update_compile_order -fileset sources_1
set top_name [get_property top [current_fileset]]
set part_name [get_property PART [current_project]]
set board_part [get_property BOARD_PART [current_project]]

set source_list ""
append source_list "Vivado version:\n"
append source_list [version]
append source_list "\n\nProject:\n"
append source_list "  xpr       : $xpr_path\n"
append source_list "  part      : $part_name\n"
append source_list "  board_part: $board_part\n"
append source_list "  top       : $top_name\n"
append source_list "  jobs      : $jobs\n"
append source_list "\nDesign sources:\n"
foreach f [get_files -of_objects [get_filesets sources_1]] {
    append source_list "  [file normalize $f]\n"
}
append source_list "\nConstraints:\n"
foreach f [get_files -of_objects [get_filesets constrs_1]] {
    append source_list "  [file normalize $f]\n"
}
append source_list "\nRuns:\n"
foreach r [get_runs] {
    append source_list "  $r : [get_property STATUS $r]\n"
}
write_text_file [file join $report_root "00_project" "project_summary.txt"] $source_list

safe_report "report_compile_order -fileset sources_1" [file join $report_root "00_project" "compile_order_sources_1.rpt"]

banner "Reset runs"
reset_run $synth_run

banner "Launch synthesis"
launch_runs $synth_run -jobs $jobs
wait_on_run $synth_run
set synth_status [get_property STATUS [get_runs $synth_run]]
puts "Synthesis status: $synth_status"
if {[string match "*Failed*" $synth_status]} {
    copy_matching_files $synth_dir [file join $report_root "04_run_artifacts" $synth_run] {"*.rpt" "*.log" "*.jou" "*.str" "*.xml"}
    error "Synthesis failed: $synth_status"
}

open_run $synth_run -name synth_result
banner "Synthesis reports"
safe_report "report_utilization" [file join $report_root "01_synthesis" "utilization_synth.rpt"]
safe_report "report_timing_summary -delay_type max -max_paths 50 -check_timing_verbose" [file join $report_root "01_synthesis" "timing_summary_synth.rpt"]
safe_report "report_timing -delay_type max -sort_by group -max_paths 100" [file join $report_root "01_synthesis" "timing_paths_synth.rpt"]
safe_report "report_clock_interaction -delay_type max" [file join $report_root "01_synthesis" "clock_interaction_synth.rpt"]
safe_report "report_drc" [file join $report_root "01_synthesis" "drc_synth.rpt"]
safe_report "report_methodology" [file join $report_root "01_synthesis" "methodology_synth.rpt"]
safe_report "report_power" [file join $report_root "01_synthesis" "power_synth.rpt"]
safe_report "report_high_fanout_nets -timing -load_types -max_nets 50" [file join $report_root "01_synthesis" "high_fanout_nets_synth.rpt"]
safe_report "report_control_sets -verbose" [file join $report_root "01_synthesis" "control_sets_synth.rpt"]

close_design

banner "Launch implementation and bitstream"
launch_runs $impl_run -to_step write_bitstream -jobs $jobs
wait_on_run $impl_run
set impl_status [get_property STATUS [get_runs $impl_run]]
puts "Implementation status: $impl_status"
if {[string match "*Failed*" $impl_status]} {
    copy_matching_files $impl_dir [file join $report_root "04_run_artifacts" $impl_run] {"*.rpt" "*.log" "*.jou" "*.str" "*.xml" "*.bit" "*.ltx"}
    error "Implementation failed: $impl_status"
}

open_run $impl_run -name impl_result
banner "Implementation reports"
safe_report "report_utilization" [file join $report_root "02_implementation" "utilization_impl.rpt"]
safe_report "report_timing_summary -delay_type max -max_paths 50 -check_timing_verbose" [file join $report_root "02_implementation" "timing_summary_impl.rpt"]
safe_report "report_timing -delay_type max -sort_by group -max_paths 100" [file join $report_root "02_implementation" "timing_paths_impl.rpt"]
safe_report "report_route_status" [file join $report_root "02_implementation" "route_status_impl.rpt"]
safe_report "report_clock_interaction -delay_type max" [file join $report_root "02_implementation" "clock_interaction_impl.rpt"]
safe_report "report_drc" [file join $report_root "02_implementation" "drc_impl.rpt"]
safe_report "report_methodology" [file join $report_root "02_implementation" "methodology_impl.rpt"]
safe_report "report_power" [file join $report_root "02_implementation" "power_impl.rpt"]
safe_report "report_io" [file join $report_root "02_implementation" "io_impl.rpt"]
safe_report "report_ssn" [file join $report_root "02_implementation" "ssn_impl.rpt"]
safe_report "report_incremental_reuse" [file join $report_root "02_implementation" "incremental_reuse_impl.rpt"]
set timing_paths [get_timing_paths -max_paths 100 -delay_type max]
if {[llength $timing_paths] > 0} {
    if {[catch {
        report_design_analysis -timing -logic_level_distribution -of_timing_paths $timing_paths -file [file join $report_root "02_implementation" "design_analysis_impl.rpt"]
    } err]} {
        set out_file [file join $report_root "02_implementation" "design_analysis_impl.rpt"]
        set fp [open $out_file w]
        puts $fp "Report command failed:"
        puts $fp "report_design_analysis -timing -logic_level_distribution -of_timing_paths <top 100 max timing paths>"
        puts $fp ""
        puts $fp $err
        close $fp
        puts "WARNING: report failed: $out_file"
        puts "WARNING: $err"
    }
} else {
    write_text_file [file join $report_root "02_implementation" "design_analysis_impl.rpt"] "No timing paths returned by get_timing_paths.\n"
}

set bit_files [glob -nocomplain -directory $impl_dir "*.bit"]
set ltx_files [glob -nocomplain -directory $impl_dir "*.ltx"]
set bit_summary "Bitstream files:\n"
foreach f $bit_files {
    append bit_summary "  [file normalize $f]\n"
    file copy -force $f [file join $report_root "03_bitstream" [file tail $f]]
}
append bit_summary "\nDebug probe files:\n"
foreach f $ltx_files {
    append bit_summary "  [file normalize $f]\n"
    file copy -force $f [file join $report_root "03_bitstream" [file tail $f]]
}
write_text_file [file join $report_root "03_bitstream" "bitstream_summary.txt"] $bit_summary

copy_matching_files $synth_dir [file join $report_root "04_run_artifacts" $synth_run] {"*.rpt" "*.log" "*.jou" "*.str" "*.xml"}
copy_matching_files $impl_dir  [file join $report_root "04_run_artifacts" $impl_run]  {"*.rpt" "*.log" "*.jou" "*.str" "*.xml" "*.bit" "*.ltx"}

set end_time [clock format [clock seconds] -format "%Y-%m-%d %H:%M:%S"]
set final_summary ""
append final_summary "Vivado non-simulation full flow completed.\n"
append final_summary "Start time : $start_time\n"
append final_summary "End time   : $end_time\n"
append final_summary "Project    : $xpr_path\n"
append final_summary "Part       : $part_name\n"
append final_summary "Top        : $top_name\n"
append final_summary "Jobs       : $jobs\n"
append final_summary "Synthesis  : $synth_status\n"
append final_summary "Impl       : $impl_status\n"
append final_summary "Reports    : $report_root\n"
write_text_file [file join $report_root "final_summary.txt"] $final_summary

puts $final_summary
close_project
exit 0
