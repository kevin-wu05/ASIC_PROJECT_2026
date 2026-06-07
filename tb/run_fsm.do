vlib work
vmap work work

vlog rtl/reaction_fsm.v tb/tb_reaction_fsm.v
vsim -onfinish stop -c tb_reaction_fsm -do "run -all; quit -sim"

vlog rtl/*.v tb/tb_start_armed.v
vsim -onfinish stop -c tb_start_armed -do "run -all; quit -sim"
