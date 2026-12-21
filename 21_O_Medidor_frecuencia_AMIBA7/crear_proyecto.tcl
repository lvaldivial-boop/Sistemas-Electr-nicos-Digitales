# crear_proyecto.tcl : medidor de frecuencia del reloj 555 en la AMIBA 7 (apendice O)
# En la consola Tcl de Vivado:  cd C:/medidor_amiba7   y luego   source crear_proyecto.tcl
set dir [file dirname [file normalize [info script]]]
create_project -force medidor_amiba7 $dir/vivado_proj -part xc7s25csga225-1
add_files [glob $dir/src/*.vhd]
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -fileset constrs_1 $dir/amiba7_medidor.xdc
add_files -fileset sim_1 [list $dir/sim/medidor_tb.vhd $dir/sim/tb_top.vhd]
set_property file_type {VHDL 2008} [get_files {medidor_tb.vhd tb_top.vhd}]
set_property top medidor_top_amiba7 [current_fileset]
set_property top medidor_tb [get_filesets sim_1]
update_compile_order -fileset sources_1
# Genera el bitstream de una vez (tarda unos minutos):
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
puts "Bitstream: $dir/vivado_proj/medidor_amiba7.runs/impl_1/medidor_top_amiba7.bit"
