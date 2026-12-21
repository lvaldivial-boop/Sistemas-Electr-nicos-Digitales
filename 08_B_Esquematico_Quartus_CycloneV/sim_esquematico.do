# Apendice B: simula el esquematico (escrito como VHDL estructural) con el mismo banco de pruebas de la sesion 12.
# En ModelSim:  cd <carpeta apendice_B>   y luego   do sim_esquematico.do
# Simula unos 75 ms (incluye la prueba de las 262 144 posiciones): puede tardar un minuto.
vlib work
vcom -93 uart_rx.vhd uart_tx.vhd sram_ctrl.vhd sram_uart_logica.vhd sram_uart_esq.vhd sram_uart_esq_tb.vhd
vsim -voptargs=+acc work.sram_uart_esq_tb
add wave sim:/sram_uart_esq_tb/key
add wave -divider "UART"
add wave sim:/sram_uart_esq_tb/rx_fpga sim:/sram_uart_esq_tb/tx_fpga
add wave -radix ascii sim:/sram_uart_esq_tb/caracter
add wave -divider "Cables del esquematico"
add wave sim:/sram_uart_esq_tb/dut/rst_n
add wave -radix hexadecimal sim:/sram_uart_esq_tb/dut/rx_data sim:/sram_uart_esq_tb/dut/tx_data
add wave sim:/sram_uart_esq_tb/dut/req sim:/sram_uart_esq_tb/dut/we sim:/sram_uart_esq_tb/dut/c_done
add wave -radix hexadecimal sim:/sram_uart_esq_tb/dut/c_addr sim:/sram_uart_esq_tb/dut/c_wdata sim:/sram_uart_esq_tb/dut/c_rdata
add wave -divider "Logica"
add wave sim:/sram_uart_esq_tb/dut/u_logica/state
add wave sim:/sram_uart_esq_tb/ledg
add wave -divider "Resultados"
add wave sim:/sram_uart_esq_tb/ok_hola sim:/sram_uart_esq_tb/ok_w sim:/sram_uart_esq_tb/ok_r sim:/sram_uart_esq_tb/ok_pass
run 90 ms
wave zoom full
