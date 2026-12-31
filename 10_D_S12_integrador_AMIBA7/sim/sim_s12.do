# Simulacion de la sesion 12 en la AMIBA 7 (apendice D) en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>/sim   y luego   do sim_s12.do
vlib work
vcom -2008 ../uart_tx.vhd ../uart_rx.vhd ../mem_ctrl.vhd ../mem_uart.vhd ../amiba7_s12_top.vhd tb_s12.vhd
vsim -voptargs=+acc work.tb_s12
add wave sim:/tb_s12/*
run 55 ms
wave zoom full
