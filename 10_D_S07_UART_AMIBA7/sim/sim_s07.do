# Simulacion de la sesion 7 en la AMIBA 7 (apendice D) en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>/sim   y luego   do sim_s07.do
vlib work
vcom -2008 ../uart_tx.vhd ../uart_rx.vhd ../uart_loop.vhd ../uart_auto.vhd ../uart_eco.vhd ../amiba7_s07_top.vhd tb_s07.vhd
vsim -voptargs=+acc work.tb_s07
add wave sim:/tb_s07/*
run 1 ms
wave zoom full
