vlib work
vmap work work

vlog rtl/*.v tb/tb_basys3_top.v
vsim -onfinish stop -c tb_basys3_top -do "run -all; quit -sim"
