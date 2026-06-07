# Vivado Non-Simulation Full Flow Report

Run date: 2026-06-07

## Result

The non-simulation Vivado flow completed successfully.

- Project: `D:\ASIC\VIVADO_PROJECT\VIVADO_PROJECT.xpr`
- Source root: `D:\ASIC\ASIC_PROJECT_2026`
- Vivado: `2025.2.1`
- Part: `xc7a35tcpg236-1`
- Top: `basys3_top`
- Jobs: `8`
- Synthesis: `synth_design Complete!`
- Implementation: `write_bitstream Complete!`
- Latest rerun: `2026-06-07 01:30:06` to `2026-06-07 01:33:59`
- Latest terminal capture: `D:\ASIC\ASIC_PROJECT_2026\vivado_reports\logs\vivado_full_flow_terminal_20260607_013003.txt`
- Bitstream: `D:\ASIC\ASIC_PROJECT_2026\vivado_reports\03_bitstream\basys3_top.bit`

## Key Checks

Implementation timing:

- WNS: `0.596 ns`
- TNS: `0.000 ns`
- Failing endpoints: `0`
- WPWS: `4.500 ns`
- TPWS: `0.000 ns`
- Timing summary says: `All user specified timing constraints are met.`

Synthesis timing:

- WNS: `0.682 ns`
- TNS: `0.000 ns`
- Failing endpoints: `0`
- Timing summary says: `All user specified timing constraints are met.`

Route status:

- Logical nets: `3819`
- Routable nets: `2201`
- Fully routed nets: `2201`
- Nets with routing errors: `0`

Implementation utilization:

- Slice LUTs: `1801 / 20800` (`8.66%`)
- Slice Registers: `286 / 41600` (`0.69%`)
- Block RAM Tile: `0 / 50` (`0.00%`)
- DSPs: `0 / 90` (`0.00%`)
- Bonded IOB: `46 / 106` (`43.40%`)
- BUFGCTRL: `1 / 32` (`3.13%`)

Power estimate:

- Total On-Chip Power: `0.084 W`
- Dynamic: `0.012 W`
- Device Static: `0.072 W`
- Junction Temperature: `25.4 C`
- Confidence Level: `Medium`

## Full Logs

The chat output can truncate long Vivado runs. The latest rerun was captured in real time with PowerShell `Tee-Object`, so the local log files are complete even when terminal/chat output is truncated.

Latest complete logs:

- `vivado_reports\logs\vivado_full_flow_20260607_013003.log`
- `vivado_reports\logs\vivado_full_flow_terminal_20260607_013003.txt`
- `vivado_reports\logs\vivado_full_flow_latest.log`
- `vivado_reports\logs\vivado_full_flow_latest.jou`

Previous complete logs:

- `vivado_reports\logs\vivado_full_flow_20260607_011612.log`
- `vivado_reports\logs\vivado_full_flow_20260607_011612.jou`
- `vivado_reports\logs\vivado_impl_analysis_20260607_012055.log`
- `vivado_reports\logs\vivado_impl_analysis_20260607_012055.jou`

The first failed Tcl attempt is also preserved for traceability:

- `vivado_reports\logs\vivado_failed_first_attempt_20260607_011520.log`
- `vivado_reports\logs\vivado_failed_first_attempt_20260607_011520.jou`

The failed first attempt stopped before synthesis because the Tcl script used a Vivado project property not available in this environment. The script was corrected and the final full flow passed.

## Report Directory

```text
vivado_reports/
  00_project/
    compile_order_sources_1.rpt
    project_summary.txt
  01_synthesis/
    utilization_synth.rpt
    timing_summary_synth.rpt
    timing_paths_synth.rpt
    clock_interaction_synth.rpt
    drc_synth.rpt
    methodology_synth.rpt
    power_synth.rpt
    high_fanout_nets_synth.rpt
    control_sets_synth.rpt
  02_implementation/
    utilization_impl.rpt
    timing_summary_impl.rpt
    timing_paths_impl.rpt
    route_status_impl.rpt
    clock_interaction_impl.rpt
    drc_impl.rpt
    methodology_impl.rpt
    power_impl.rpt
    io_impl.rpt
    ssn_impl.rpt
    incremental_reuse_impl.rpt
    design_analysis_impl.rpt
  03_bitstream/
    basys3_top.bit
    bitstream_summary.txt
  04_run_artifacts/
    synth_1/
    impl_1/
  logs/
    vivado_full_flow_20260607_013003.log
    vivado_full_flow_terminal_20260607_013003.txt
    vivado_full_flow_latest.log
    vivado_full_flow_latest.jou
    vivado_full_flow_20260607_011612.log
    vivado_full_flow_20260607_011612.jou
    vivado_impl_analysis_20260607_012055.log
    vivado_impl_analysis_20260607_012055.jou
  final_summary.txt
  README.md
  VIVADO_RUN_REPORT.md
```

## Manual Re-Run

Recommended command:

```powershell
cd D:\ASIC\ASIC_PROJECT_2026
powershell -ExecutionPolicy Bypass -File scripts\run_vivado_full_flow.ps1
```

Direct Vivado command:

```powershell
cd D:\ASIC\ASIC_PROJECT_2026
vivado -mode batch -source scripts\run_vivado_full_flow.tcl
```

Both commands run the non-simulation flow with `-jobs 8`.
