# Simulacion del sistema completo (sesion 12) en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_12>   y luego   do sim_sistema.do
# Simula unos 75 ms (incluye la prueba de las 262 144 posiciones): puede tardar un minuto.
vlib work
vcom -93 uart_rx.vhd uart_tx.vhd sram_ctrl.vhd sram_uart.vhd sram_uart_tb.vhd
vsim -voptargs=+acc work.sram_uart_tb
add wave sim:/sram_uart_tb/key
add wave -divider "UART"
add wave sim:/sram_uart_tb/rx_fpga sim:/sram_uart_tb/tx_fpga
add wave -radix ascii sim:/sram_uart_tb/caracter
add wave sim:/sram_uart_tb/ultima
add wave -divider "Sistema"
add wave sim:/sram_uart_tb/dut/state
add wave -radix hexadecimal sim:/sram_uart_tb/dut/addr
add wave sim:/sram_uart_tb/ledg
add wave -radix unsigned sim:/sram_uart_tb/ledr
add wave -divider "SRAM"
add wave sim:/sram_uart_tb/we_n sim:/sram_uart_tb/oe_n
add wave -divider "Resultados"
add wave sim:/sram_uart_tb/ok_hola sim:/sram_uart_tb/ok_w sim:/sram_uart_tb/ok_r sim:/sram_uart_tb/ok_pass
run 90 ms
wave zoom full
