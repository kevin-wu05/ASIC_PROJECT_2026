vlib work
vmap work work

vlog rtl/*.v tb/tb_main_fsm.v
vsim -onfinish stop -c tb_main_fsm -do "run -all; quit -sim"
