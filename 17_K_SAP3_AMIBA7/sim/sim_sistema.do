# sim_sistema.do : simula la tarjeta completa con tb_sap3 (el banco de pruebas hace de PuTTY)
# Uso:   cd <carpeta sim>   y luego   do sim_sistema.do
# OJO: simula cientos de milisegundos de la tarjeta a 50 MHz; en ModelSim Starter puede tardar mucho.
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/sap1_util_pkg.vhd ../src/sap3_pkg.vhd
vcom -93 ../src/debounce.vhd ../src/buttons5.vhd ../src/clock_gen.vhd ../src/display7seg.vhd
vcom -93 ../src/fifo8.vhd ../src/uart_rx.vhd ../src/uart_tx.vhd ../src/lcd_hd44780.vhd
vcom -93 ../src/sap3_cpu.vhd ../src/sap3_memory.vhd ../src/sap3_monitor.vhd ../src/sap3_panel.vhd ../src/sap3_amiba7_top.vhd
vcom -93 tb_sap3.vhd
vsim -t ns work.tb_sap3
add wave /tb_sap3/rx_line /tb_sap3/tx_line
add wave -radix hex /tb_sap3/led
run -all
wave zoom full
