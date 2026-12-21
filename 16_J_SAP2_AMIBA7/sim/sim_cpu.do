# sim_cpu.do : simula la CPU SAP-2 con la multiplicacion precargada (rapido)
# Uso:   cd <carpeta sim>   y luego   do sim_cpu.do
# Debe terminar con:  OK: 12 x 8 = 60H (96); A=60 B=0C C=00 Z=1; CPU detenida en HLT
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/sap2_cpu.vhd ../src/sap2_memory.vhd
vcom -93 tb_sap2_cpu.vhd
vsim -t ns work.tb_sap2_cpu
add wave -divider "Control"
add wave /tb_sap2_cpu/clr /tb_sap2_cpu/en
add wave -radix unsigned /tb_sap2_cpu/t
add wave -radix unsigned /tb_sap2_cpu/estados
add wave -divider "Registros"
add wave -radix hex /tb_sap2_cpu/pc /tb_sap2_cpu/ir
add wave -radix hex /tb_sap2_cpu/a /tb_sap2_cpu/b /tb_sap2_cpu/c
add wave /tb_sap2_cpu/s /tb_sap2_cpu/z
add wave -divider "Salida"
add wave -radix hex /tb_sap2_cpu/out3
add wave -radix unsigned /tb_sap2_cpu/out3
add wave /tb_sap2_cpu/out3_ev /tb_sap2_cpu/halted
run -all
wave zoom full
