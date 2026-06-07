vlib work
vmap work work

vlog rtl/tick_gen.v tb/tb_tick_gen.v
vsim -onfinish stop -c tb_tick_gen -do "run -all; quit -sim"

vlog rtl/debounce_onepulse.v tb/tb_debounce_onepulse.v
vsim -onfinish stop -c tb_debounce_onepulse -do "run -all; quit -sim"

vlog rtl/timer_ms.v tb/tb_timer_ms.v
vsim -onfinish stop -c tb_timer_ms -do "run -all; quit -sim"

vlog rtl/history_avg3.v tb/tb_history_avg3.v
vsim -onfinish stop -c tb_history_avg3 -do "run -all; quit -sim"

vlog rtl/rng_lfsr.v tb/tb_rng_lfsr.v
vsim -onfinish stop -c tb_rng_lfsr -do "run -all; quit -sim"

vlog rtl/seg_decode.v rtl/seg_mux_driver.v tb/tb_seg_display.v
vsim -onfinish stop -c tb_seg_display -do "run -all; quit -sim"
