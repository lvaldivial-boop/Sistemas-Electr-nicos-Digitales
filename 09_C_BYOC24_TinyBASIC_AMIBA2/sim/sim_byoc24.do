# Simulacion del BYOC-24 con Tiny BASIC en ModelSim / Questa (apendice C)
# En la ventana Transcript:  cd <esta carpeta>   y luego   do sim_byoc24.do
# La ROM del BASIC es grande: compilar y simular puede tardar uno o dos minutos.
vlib work
vcom -93 byoc_rom_pkg.vhd ram_sdp.vhd uart_rx.vhd uart_tx.vhd byoc24_core.vhd byoc24_tb.vhd
vsim -voptargs=+acc work.byoc24_tb
add wave sim:/byoc24_tb/reset_n
add wave -divider "UART (40 ciclos por bit)"
add wave sim:/byoc24_tb/ser_in sim:/byoc24_tb/ser_out
add wave -radix ascii sim:/byoc24_tb/caracter
add wave sim:/byoc24_tb/ultima
add wave -radix unsigned sim:/byoc24_tb/prompts
add wave -divider "CPU"
add wave -radix hexadecimal sim:/byoc24_tb/areg
add wave -divider "Resultados"
add wave sim:/byoc24_tb/vio_banner sim:/byoc24_tb/vio_14 sim:/byoc24_tb/vio_25
run 500 ms
wave zoom full
