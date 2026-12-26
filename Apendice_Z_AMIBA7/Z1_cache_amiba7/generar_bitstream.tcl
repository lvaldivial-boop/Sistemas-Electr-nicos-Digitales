# Sintetiza, implementa y genera el .bit (y el .bin para la memoria flash).
# Uso: en la consola Tcl de Vivado, desde esta carpeta:  source generar_bitstream.tcl
if {[catch {current_project}]} { open_project ./vivado/cache_amiba7_top.xpr }
reset_run synth_1
launch_runs synth_1 -jobs 4
wait_on_run synth_1
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
puts "Bitstream: [file normalize ./vivado/cache_amiba7_top.runs/impl_1/cache_amiba7_top.bit]"
