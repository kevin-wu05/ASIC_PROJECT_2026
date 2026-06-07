vlib work
vmap work work

vlog rtl/vga_timing.v rtl/vga_display.v tb/tb_vga_timing.v tb/tb_vga_display.v

vsim -onfinish stop -c tb_vga_timing -do "run -all; quit -sim"
vsim -onfinish stop -c tb_vga_display -do "run -all; quit -sim"
