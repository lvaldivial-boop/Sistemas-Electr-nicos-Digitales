# Simulacion del medidor completo en ModelSim (apendice O)
# En la ventana Transcript:  cd <carpeta sim>   y luego   do sim_top.do
# Lectura acelerada (cada 1 ms). Unos 40 ms simulados. l1 y l2 muestran el texto del LCD.
vlib work
vcom -2008 ../src/divisor_seq.vhd ../src/medidor_frecuencia.vhd ../src/display_hex4.vhd ../src/lcd_ctrl.vhd ../src/medidor_top_amiba7.vhd tb_top.vhd
vsim -voptargs=+acc work.tb_top
add wave sim:/tb_top/PB1 sim:/tb_top/CLK_IN sim:/tb_top/SEL_IN
add wave -radix binary sim:/tb_top/LED
add wave -divider "Lectura"
add wave -radix unsigned sim:/tb_top/dut/f_l sim:/tb_top/dut/d_l sim:/tb_top/dut/pulsos
add wave sim:/tb_top/dut/sin_l
add wave -divider "Texto del LCD"
add wave -radix ascii sim:/tb_top/dut/l1 sim:/tb_top/dut/l2
add wave -radix hexadecimal sim:/tb_top/dut/disp_val
run -all
wave zoom full
