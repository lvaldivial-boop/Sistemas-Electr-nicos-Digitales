# Simulacion exhaustiva del sumador de 4 bits en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>   y luego   do sim_sumador4.do
vlib work
vcom -93 full_adder.vhd sumador4_rtl.vhd sumador4_top.vhd tb_sumador4.vhd
vsim -voptargs=+acc work.tb_sumador4
add wave -divider "Entradas"
add wave -radix unsigned sim:/tb_sumador4/a sim:/tb_sumador4/b
add wave sim:/tb_sumador4/cin
add wave -divider "Acarreos entre celdas"
add wave sim:/tb_sumador4/estructural/c
add wave -divider "Resultados (5 bits)"
add wave -radix unsigned sim:/tb_sumador4/r_est sim:/tb_sumador4/r_rtl
run 5200 ns
wave zoom full
