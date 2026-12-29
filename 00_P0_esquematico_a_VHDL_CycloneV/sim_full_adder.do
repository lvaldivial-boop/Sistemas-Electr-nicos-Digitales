# Simulacion de la celda full_adder en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>   y luego   do sim_full_adder.do
vlib work
vcom -93 full_adder.vhd tb_full_adder.vhd
vsim -voptargs=+acc work.tb_full_adder
add wave -divider "Entradas"
add wave sim:/tb_full_adder/a sim:/tb_full_adder/b sim:/tb_full_adder/cin
add wave -divider "Cable interno"
add wave sim:/tb_full_adder/dut/p
add wave -divider "Salidas"
add wave sim:/tb_full_adder/s sim:/tb_full_adder/cout
run 100 ns
wave zoom full
