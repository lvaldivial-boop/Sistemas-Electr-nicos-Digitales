# Simulacion del transmisor UART en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_7>   y luego   do sim_uart_tx.do
vlib work
vcom -93 uart_tx.vhd uart_tx_tb.vhd
vsim -voptargs=+acc work.uart_tx_tb
add wave -divider "Entradas"
add wave sim:/uart_tx_tb/clk sim:/uart_tx_tb/rst_n sim:/uart_tx_tb/start
add wave -radix hexadecimal sim:/uart_tx_tb/data
add wave -divider "Linea serie"
add wave sim:/uart_tx_tb/tx sim:/uart_tx_tb/busy
add wave -divider "Interno"
add wave sim:/uart_tx_tb/dut/state
add wave -radix unsigned sim:/uart_tx_tb/dut/idx sim:/uart_tx_tb/dut/cnt
run 200 us
wave zoom full
