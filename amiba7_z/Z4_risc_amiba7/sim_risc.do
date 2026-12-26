# Simulacion de la practica Z.4 RISC-8 en ModelSim (version AMIBA 7)
# Uso: en ModelSim, File > Change Directory... y elegir la carpeta Z4_risc_amiba7
#      (la que tiene src/ y sim/); luego en la ventana Transcript escribir:
#      do sim_risc.do
# El banco de pruebas imprime en Transcript los resultados y al final
# "TODO CORRECTO" o "FALLO". Solo se compila el nucleo de la practica;
# para revisar tambien el top de la tarjeta (LCD, display) use compilar_todo.do

if {[runStatus] ne "nodesign"} { quit -sim }
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work
vcom -93 -work work src/programa_pkg.vhd src/risc8.vhd sim/tb_risc.vhd
vsim -voptargs=+acc work.tb_risc
add wave sim:/tb_risc/clk sim:/tb_risc/rst
add wave -divider "Busqueda"
add wave -radix unsigned sim:/tb_risc/dut/pc
add wave -radix hexadecimal sim:/tb_risc/dut/ir
add wave -radix unsigned sim:/tb_risc/dut/M(20)
add wave -radix hexadecimal sim:/tb_risc/dut/op
add wave -divider "Registros"
add wave -radix unsigned sim:/tb_risc/dut/R
add wave -divider "Resultado"
add wave -radix unsigned sim:/tb_risc/res sim:/tb_risc/cyc
add wave sim:/tb_risc/halt
run 1 us
wave zoom full
