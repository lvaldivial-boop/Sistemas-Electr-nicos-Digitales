# Corre el banco de pruebas tb_dram en el simulador de Vivado (400us).
# Uso: en la consola Tcl de Vivado, desde esta carpeta:  source simular.tcl
# Al final la consola debe mostrar "TODO CORRECTO" (comparar con resultado_simulacion.txt).
if {[catch {current_project}]} { open_project ./vivado/dram_amiba7_top.xpr }
launch_simulation
