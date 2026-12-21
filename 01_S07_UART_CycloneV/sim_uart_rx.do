# Simulacion del receptor UART en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_7>   y luego   do sim_uart_rx.do
vlib work
vcom -93 uart_rx.vhd uart_rx_tb.vhd
vsim -voptargs=+acc work.uart_rx_tb
add wave -divider "Linea serie"
add wave sim:/uart_rx_tb/clk sim:/uart_rx_tb/rst_n sim:/uart_rx_tb/rx
add wave -divider "Interno"
add wave sim:/uart_rx_tb/dut/rx_s sim:/uart_rx_tb/dut/state
add wave -radix unsigned sim:/uart_rx_tb/dut/idx sim:/uart_rx_tb/dut/cnt
add wave -divider "Salida"
add wave sim:/uart_rx_tb/valid
add wave -radix hexadecimal sim:/uart_rx_tb/data sim:/uart_rx_tb/ultimo
run 250 us
wave zoom full
