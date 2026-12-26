# Simulacion de la practica Z.3 DRAM en ModelSim (version AMIBA 7)
# Uso: en ModelSim, File > Change Directory... y elegir la carpeta Z3_dram_amiba7
#      (la que tiene src/ y sim/); luego en la ventana Transcript escribir:
#      do sim_dram.do
# El banco de pruebas imprime en Transcript los resultados y al final
# "TODO CORRECTO" o "FALLO". Solo se compila el nucleo de la practica;
# para revisar tambien el top de la tarjeta (LCD, display) use compilar_todo.do

if {[runStatus] ne "nodesign"} { quit -sim }
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work
vcom -93 -work work src/dram_modelo.vhd src/controlador_dram.vhd src/prueba_dram.vhd sim/tb_dram.vhd
vsim -voptargs=+acc work.tb_dram
add wave sim:/tb_dram/clk sim:/tb_dram/rst sim:/tb_dram/ref_en
add wave -divider "Prueba"
add wave sim:/tb_dram/dut/fase
add wave -radix unsigned sim:/tb_dram/dut/a
add wave -divider "Bus de la DRAM"
add wave sim:/tb_dram/dut/ras_n sim:/tb_dram/dut/cas_n sim:/tb_dram/dut/we_n
add wave -radix unsigned sim:/tb_dram/dut/d_addr
add wave -radix hexadecimal sim:/tb_dram/dut/d_din sim:/tb_dram/dut/d_dout
add wave -divider "Controlador"
add wave sim:/tb_dram/dut/u_ctl/estado sim:/tb_dram/dut/u_ctl/pendiente
add wave -radix unsigned sim:/tb_dram/dut/u_ctl/ref_fila
add wave -divider "Edad de las filas 0 y 15"
add wave -radix unsigned sim:/tb_dram/dut/u_dram/edad(0) sim:/tb_dram/dut/u_dram/edad(15)
add wave -divider "Resultado"
add wave -radix unsigned sim:/tb_dram/err sim:/tb_dram/nref
run 400 us
wave zoom full
