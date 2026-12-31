# Simulacion de la sesion 10 en la AMIBA 7 (apendice D) en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>/sim   y luego   do sim_s10.do
vlib work
vcom -2008 ../mem_ctrl.vhd ../mem_test.vhd ../amiba7_s10_top.vhd tb_s10.vhd
vsim -voptargs=+acc work.tb_s10
add wave sim:/tb_s10/*
run 60 ms
wave zoom full
