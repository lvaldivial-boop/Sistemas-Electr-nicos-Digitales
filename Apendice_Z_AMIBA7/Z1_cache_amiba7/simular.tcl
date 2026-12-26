# Corre el banco de pruebas tb_cache en el simulador de Vivado (200us).
# Uso: en la consola Tcl de Vivado, desde esta carpeta:  source simular.tcl
# Al final la consola debe mostrar "TODO CORRECTO" (comparar con resultado_simulacion.txt).
if {[catch {current_project}]} { open_project ./vivado/cache_amiba7_top.xpr }
launch_simulation
