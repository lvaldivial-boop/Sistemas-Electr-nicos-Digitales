# Simulacion de la practica Z.1 cache en ModelSim (version AMIBA 7)
# Uso: en ModelSim, File > Change Directory... y elegir la carpeta Z1_cache_amiba7
#      (la que tiene src/ y sim/); luego en la ventana Transcript escribir:
#      do sim_cache.do
# El banco de pruebas imprime en Transcript los resultados y al final
# "TODO CORRECTO" o "FALLO". Solo se compila el nucleo de la practica;
# para revisar tambien el top de la tarjeta (LCD, display) use compilar_todo.do

if {[runStatus] ne "nodesign"} { quit -sim }
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work
vcom -93 -work work src/mem_lenta.vhd src/cache_dm.vhd src/gen_trazas.vhd src/sistema_cache.vhd sim/tb_cache.vhd
vsim -voptargs=+acc work.tb_cache
add wave sim:/tb_cache/clk sim:/tb_cache/rst sim:/tb_cache/patron
add wave -divider "Procesador"
add wave -radix unsigned sim:/tb_cache/addr
add wave sim:/tb_cache/ack
add wave -radix hexadecimal sim:/tb_cache/data
add wave -divider "Cache"
add wave sim:/tb_cache/dut/u_cache/estado sim:/tb_cache/dut/u_cache/acierto sim:/tb_cache/dut/u_cache/fallo
add wave -radix unsigned sim:/tb_cache/dut/u_cache/idx
add wave -divider "Memoria lenta"
add wave sim:/tb_cache/dut/u_mem/mem_req sim:/tb_cache/dut/u_mem/mem_ack
add wave -divider "Contadores"
add wave -radix unsigned sim:/tb_cache/h sim:/tb_cache/m sim:/tb_cache/c
run 200 us
wave zoom full
