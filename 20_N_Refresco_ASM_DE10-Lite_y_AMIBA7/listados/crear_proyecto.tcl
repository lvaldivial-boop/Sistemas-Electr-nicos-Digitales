# crear_proyecto.tcl : maquina dispensadora de refresco en la AMIBA 7
# (Spartan-7 XC7S25CSGA225-1)
# Uso (consola Tcl de Vivado, o Tools > Run Tcl Script):
#   source crear_proyecto.tcl                -> solo crea el proyecto
#   vivado -mode batch -source crear_proyecto.tcl -tclargs bitstream
#                                            -> crea, sintetiza, implementa y genera el .bit
set dir [file dirname [file normalize [info script]]]
create_project -force refresco_amiba7 $dir/vivado_proj -part xc7s25csga225-1
add_files [list $dir/src/amiba7_refresco_top.v $dir/src/controlador.v \
                $dir/src/modulos.v $dir/src/lcd16x2.v]
add_files -fileset constrs_1 $dir/amiba7_refresco.xdc
add_files -fileset sim_1 $dir/src/tb_controlador.v
set_property top amiba7_refresco_top [current_fileset]
set_property top tb_controlador [get_filesets sim_1]
update_compile_order -fileset sources_1
if {[info exists argv] && [lsearch $argv bitstream] >= 0} {
    launch_runs impl_1 -to_step write_bitstream -jobs 4
    wait_on_run impl_1
    puts "Bitstream: $dir/vivado_proj/refresco_amiba7.runs/impl_1/amiba7_refresco_top.bit"
}
