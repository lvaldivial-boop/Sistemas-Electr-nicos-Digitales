# sim_sistema.do : simula la tarjeta completa con tb_sap2 (el banco de pruebas hace de PuTTY)
# Multiplicacion precargada y division 20/6 ensamblada por la linea serie.
# Uso:   cd <carpeta sim>   y luego   do sim_sistema.do
# OJO: simula ~110 ms de la tarjeta a 50 MHz; en ModelSim Starter puede tardar bastante.
# Debe terminar con:  OK: 12 x 8 = 60H y 20 / 6 = 3 residuo 2
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/sap1_util_pkg.vhd ../src/sap2_pkg.vhd
vcom -93 ../src/debounce.vhd ../src/buttons5.vhd ../src/clock_gen.vhd ../src/display7seg.vhd
vcom -93 ../src/fifo8.vhd ../src/uart_rx.vhd ../src/uart_tx.vhd ../src/lcd_hd44780.vhd
vcom -93 ../src/sap2_cpu.vhd ../src/sap2_memory.vhd ../src/sap2_monitor.vhd ../src/sap2_panel.vhd ../src/sap2_amiba7_top.vhd
vcom -93 tb_sap2.vhd
vsim -t ns work.tb_sap2
add wave /tb_sap2/rx_line /tb_sap2/tx_line
add wave -radix hex /tb_sap2/led
run -all
wave zoom full
