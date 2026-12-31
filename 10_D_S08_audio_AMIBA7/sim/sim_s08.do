# Simulacion de la sesion 8 en la AMIBA 7 (apendice D) en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>/sim   y luego   do sim_s08.do
vlib work
vcom -2008 ../sine_rom.vhd ../dac_spi.vhd ../amiba7_s08_top.vhd tb_s08.vhd
vsim -voptargs=+acc work.tb_s08
add wave sim:/tb_s08/*
run 30 ms
wave zoom full
