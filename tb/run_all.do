vlib work
vmap work work

vlog rtl/*.v tb/tb_tick_gen.v
vsim -onfinish stop -c tb_tick_gen -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_debounce_onepulse.v
vsim -onfinish stop -c tb_debounce_onepulse -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_timer_ms.v
vsim -onfinish stop -c tb_timer_ms -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_history_avg3.v
vsim -onfinish stop -c tb_history_avg3 -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_rng_lfsr.v
vsim -onfinish stop -c tb_rng_lfsr -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_seg_display.v
vsim -onfinish stop -c tb_seg_display -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_reaction_fsm.v
vsim -onfinish stop -c tb_reaction_fsm -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_start_armed.v
vsim -onfinish stop -c tb_start_armed -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_main_fsm.v
vsim -onfinish stop -c tb_main_fsm -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_vga_timing.v
vsim -onfinish stop -c tb_vga_timing -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_vga_display.v
vsim -onfinish stop -c tb_vga_display -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_basys3_top.v
vsim -onfinish stop -c tb_basys3_top -do "run -all; quit -sim"

quit -f
