# ModelSim Testbench Guide

All new testbenches are written in Verilog/Verilog-2001, not SystemVerilog.
Run them from the project root `D:\ASIC\ASIC_PROJECT_2026`.

## Command-Line Regression

Run the full regression:

```tcl
vsim -c -do tb/run_all.do
```

Run groups:

```tcl
vsim -c -do tb/run_unit.do
vsim -c -do tb/run_fsm.do
vsim -c -do tb/run_integration.do
vsim -c -do tb/run_vga.do
vsim -c -do tb/run_top.do
```

Legacy-compatible entry points:

```tcl
vsim -c -do tb/run_modelsim.do
vsim -c -do tb/run_requirements.do
```

## Manual ModelSim GUI Use

1. Open ModelSim.
2. Change directory to this project root:

```tcl
cd D:/ASIC/ASIC_PROJECT_2026
```

3. Run a script:

```tcl
do tb/run_all.do
```

For waveform debug, compile manually and start a GUI simulation:

```tcl
vlib work
vmap work work
vlog rtl/*.v tb/tb_main_fsm.v
vsim tb_main_fsm
add wave -r /*
run -all
```

## Testbench Coverage

- `tb_tick_gen.v`: tick period, one-cycle pulse behavior, reset restart.
- `tb_debounce_onepulse.v`: glitch filtering, stable press threshold, one pulse per press, release behavior, reset.
- `tb_timer_ms.v`: clear priority, enable gate, 1ms count, 5000 valid boundary, 5001 timeout, timeout pulse width, saturation.
- `tb_history_avg3.v`: 0/1/2/3 samples, truncating average, sliding latest-three window, reset.
- `tb_rng_lfsr.v`: seed behavior, zero-seed protection, nonzero sampled sequence, wait mapping range 500..5000.
- `tb_seg_display.v`: seven-segment symbol decode, active-low digit scanning, decimal point off, scan wrap/reset.
- `tb_reaction_fsm.v`: IDLE/WAIT/PROMPT/RESULT/AVG transitions, START release-to-advance, early react, 0/99/100/5000/5001ms boundaries, timeout, history push pulse behavior.
- `tb_start_armed.v`: START long press, short press filtering, bounce, ignored START in WAIT/PROMPT, reset while armed.
- `tb_main_fsm.v`: integrated debounced buttons, random wait range, display modes, fail cases, valid cases, latest-three average, seven-segment output.
- `tb_vga_timing.v`: 800x525 timing, active regions, hsync/vsync regions, frame wrap, pixel_stb hold.
- `tb_vga_display.v`: per-mode text length, centering, colors, blanking black, foreground pixels, value/average digit mapping for 0/7/99/100/999/1000/5000.
- `tb_basys3_top.v`: board-level reset, button mapping, LED prompt behavior, seven-segment scanning, VGA sync activity.
