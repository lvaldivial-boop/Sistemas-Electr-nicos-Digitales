# Simulacion del segundero en ModelSim / Questa (apendice E)
# En la ventana Transcript:  cd <carpeta sim>   y luego   do sim_contador.do
vlib work
vcom -2008 ../src/reloj_s.vhd ../src/contador_jk.vhd ../src/nuevo.vhd tb_contador.vhd
vsim -voptargs=+acc work.tb_contador
add wave sim:/tb_contador/clk sim:/tb_contador/rst
add wave -divider "Segundero (acelerado: 100 ciclos)"
add wave sim:/tb_contador/pulso_s
add wave -radix unsigned sim:/tb_contador/sinc/segundero/count
add wave -divider "Conteo"
add wave -radix unsigned sim:/tb_contador/conteo_s
add wave -radix unsigned sim:/tb_contador/conteo_r
add wave sim:/tb_contador/conteo_s
add wave -radix unsigned sim:/tb_contador/pulsos
run 300 us
wave zoom full
