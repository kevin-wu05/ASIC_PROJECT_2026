# Vivado Report Flow

Run from the repository root:

```powershell
cd D:\ASIC\ASIC_PROJECT_2026
vivado -mode batch -source scripts\run_vivado_full_flow.tcl
```

Recommended Windows wrapper, also saves a console log under `vivado_reports\logs`:

```powershell
cd D:\ASIC\ASIC_PROJECT_2026
powershell -ExecutionPolicy Bypass -File scripts\run_vivado_full_flow.ps1
```

The script opens:

```text
D:\ASIC\VIVADO_PROJECT\VIVADO_PROJECT.xpr
```

It does not run simulation. It resets and runs `synth_1`, then runs `impl_1`
through `write_bitstream` with `-jobs 8`.

Report layout:

```text
vivado_reports/
  00_project/        Project metadata, sources, constraints, compile order.
  01_synthesis/      Reports generated after opening synth_1.
  02_implementation/ Reports generated after opening impl_1.
  03_bitstream/      Copied bitstream and bitstream summary.
  04_run_artifacts/  Copies of Vivado run-generated .rpt/.log/.jou/.str files.
  logs/              Reserved for external command logs.
  final_summary.txt  Final run status summary.
```
