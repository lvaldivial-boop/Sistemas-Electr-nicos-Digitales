# sim_core.do : simula el nucleo SAP-1 con el programa del libro (16+20+24-4)
# Uso, en la consola de ModelSim:   cd <carpeta sim>   y luego   do sim_core.do
# Debe terminar con:  OK: OUT = 38H (56 decimal), CPU detenida en HLT
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/program_counter.vhd ../src/mar.vhd ../src/ram16x8.vhd ../src/instruction_register.vhd
vcom -93 ../src/controller_sequencer.vhd ../src/register8.vhd ../src/adder_subtractor.vhd
vcom -93 ../src/w_bus_mux.vhd ../src/halt_gate.vhd ../src/sap1_core.vhd
vcom -93 tb_sap1_core.vhd
vsim -t ns work.tb_sap1_core
add wave -divider "Reloj del SAP-1"
add wave /tb_sap1_core/clr /tb_sap1_core/en_r /tb_sap1_core/en_f
add wave -radix binary /tb_sap1_core/t_ring
add wave -divider "Registros y bus W"
add wave -radix hex /tb_sap1_core/pc /tb_sap1_core/ir_val /tb_sap1_core/w_bus
add wave -radix hex /tb_sap1_core/acc /tb_sap1_core/b_val
add wave -divider "Salida"
add wave -radix hex /tb_sap1_core/out_reg
add wave -radix unsigned /tb_sap1_core/out_reg
add wave /tb_sap1_core/out_ld /tb_sap1_core/halted
run -all
wave zoom full
