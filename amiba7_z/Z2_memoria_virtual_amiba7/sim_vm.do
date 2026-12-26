# Simulacion de la practica Z.2 memoria virtual en ModelSim (version AMIBA 7)
# Uso: en ModelSim, File > Change Directory... y elegir la carpeta Z2_memoria_virtual_amiba7
#      (la que tiene src/ y sim/); luego en la ventana Transcript escribir:
#      do sim_vm.do
# El banco de pruebas imprime en Transcript los resultados y al final
# "TODO CORRECTO" o "FALLO". Solo se compila el nucleo de la practica;
# para revisar tambien el top de la tarjeta (LCD, display) use compilar_todo.do

if {[runStatus] ne "nodesign"} { quit -sim }
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work
vcom -93 -work work src/memoria_virtual.vhd src/gen_vm.vhd src/sistema_vm.vhd sim/tb_vm.vhd
vsim -voptargs=+acc work.tb_vm
add wave sim:/tb_vm/clk sim:/tb_vm/rst sim:/tb_vm/patron
add wave -divider "Acceso"
add wave -radix hexadecimal sim:/tb_vm/va sim:/tb_vm/d
add wave sim:/tb_vm/ack
add wave -divider "MMU"
add wave sim:/tb_vm/dut/u_vm/estado
add wave -radix unsigned sim:/tb_vm/dut/u_vm/vpn sim:/tb_vm/dut/u_vm/paddr
add wave sim:/tb_vm/dut/u_vm/tlb_v
add wave -radix unsigned sim:/tb_vm/dut/u_vm/tlb_vpn sim:/tb_vm/dut/u_vm/marco_pag
add wave sim:/tb_vm/dut/u_vm/pt_valido
add wave -divider "Contadores"
add wave -radix unsigned sim:/tb_vm/th sim:/tb_vm/tm sim:/tb_vm/pf sim:/tb_vm/cyc
run 400 us
wave zoom full
