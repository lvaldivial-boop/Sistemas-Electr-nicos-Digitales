# crear_proyecto.tcl : segundero con contador binario en la AMIBA 7 (apendice E)
# Uso: Tools > Run Tcl Script, o en la consola Tcl:  source crear_proyecto.tcl
set dir [file dirname [file normalize [info script]]]
create_project -force contador_amiba7 $dir/vivado_proj -part xc7s25csga225-1
add_files [glob $dir/src/*.vhd]
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -fileset constrs_1 $dir/amiba7_contador.xdc
add_files -fileset sim_1 $dir/sim/tb_contador.vhd
set_property file_type {VHDL 2008} [get_files tb_contador.vhd]
set_property top amiba7_contador_top [current_fileset]
set_property top tb_contador [get_filesets sim_1]
update_compile_order -fileset sources_1
