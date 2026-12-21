# sim_cpu.do : simula la CPU SAP-3 con el ejemplo 12-1 precargado (rapido)
# Uso:   cd <carpeta sim>   y luego   do sim_cpu.do
# Debe terminar con:  OK: 700 + 900 = 0640H (1600); OUT 3 = 06h y 40h; SP = E000; CPU detenida en HLT
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/sap1_util_pkg.vhd ../src/sap3_pkg.vhd
vcom -93 ../src/sap3_cpu.vhd ../src/sap3_memory.vhd
vcom -93 tb_sap3_cpu.vhd
vsim -t ns work.tb_sap3_cpu
add wave -divider "Control"
add wave /tb_sap3_cpu/clr /tb_sap3_cpu/en
add wave -radix unsigned /tb_sap3_cpu/t
add wave -radix unsigned /tb_sap3_cpu/estados
add wave -divider "Registros"
add wave -radix hex /tb_sap3_cpu/pc /tb_sap3_cpu/sp /tb_sap3_cpu/ir
add wave -radix hex /tb_sap3_cpu/a /tb_sap3_cpu/b /tb_sap3_cpu/c /tb_sap3_cpu/d /tb_sap3_cpu/e
add wave -radix hex /tb_sap3_cpu/h /tb_sap3_cpu/l
add wave -radix binary /tb_sap3_cpu/f
add wave -divider "Salida"
add wave -radix hex /tb_sap3_cpu/out3
add wave /tb_sap3_cpu/out3_ev /tb_sap3_cpu/halted
run -all
wave zoom full
