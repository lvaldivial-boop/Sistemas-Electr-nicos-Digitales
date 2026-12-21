# sim_serial.do : simula la tarjeta completa; el banco de pruebas hace de PuTTY
# Carga 5+3+2-1 por la linea serie, lo ejecuta con G y revisa LEDs = 09h.
# Uso:   cd <carpeta sim>   y luego   do sim_serial.do
# OJO: simula 120 ms de la tarjeta a 50 MHz; en ModelSim Starter puede tardar bastante.
# El Transcript muestra las lineas "PUTTY> ..." y al final "OK: ... OUT = 09h".
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/sap1_util_pkg.vhd
vcom -93 ../src/program_counter.vhd ../src/mar.vhd ../src/ram16x8.vhd ../src/instruction_register.vhd
vcom -93 ../src/controller_sequencer.vhd ../src/register8.vhd ../src/adder_subtractor.vhd
vcom -93 ../src/w_bus_mux.vhd ../src/halt_gate.vhd ../src/sap1_core.vhd
vcom -93 ../src/debounce.vhd ../src/buttons5.vhd ../src/clock_gen.vhd ../src/display7seg.vhd
vcom -93 ../src/fifo8.vhd ../src/uart_rx.vhd ../src/uart_tx.vhd ../src/lcd_hd44780.vhd
vcom -93 ../src/panel_ctrl.vhd ../src/serial_monitor.vhd ../src/sap1_amiba7_top.vhd
vcom -93 tb_top_serial.vhd
vsim -t ns work.tb_top_serial
add wave /tb_top_serial/rx_line /tb_top_serial/tx_line
add wave -radix hex /tb_top_serial/led
add wave -radix unsigned /tb_top_serial/led
run -all
wave zoom full
