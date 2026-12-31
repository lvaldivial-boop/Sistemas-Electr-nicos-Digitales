# crear_proyecto.tcl : sesion 7 en la AMIBA 7 (Spartan-7 XC7S25CSGA225-1)
# Uso (consola Tcl de Vivado, o 'Tools > Run Tcl Script'):
#     source crear_proyecto.tcl                 -> solo crea el proyecto
#     vivado -mode batch -source crear_proyecto.tcl -tclargs bitstream   -> crea, sintetiza, implementa y genera .bit
set dir [file dirname [file normalize [info script]]]
create_project -force amiba7_s07 $dir/vivado_proj -part xc7s25csga225-1
add_files [glob $dir/*.vhd]
set_property file_type {VHDL 2008} [get_files *.vhd]
add_files -fileset constrs_1 $dir/amiba7_s07.xdc
set_property top amiba7_s07_top [current_fileset]
set_property generic {VARIANTE=2} [current_fileset]   ;# 0 = lazo, 1 = envia A, 2 = eco
update_compile_order -fileset sources_1
if {[info exists argv] && [lsearch $argv bitstream] >= 0} {
  launch_runs impl_1 -to_step write_bitstream -jobs 4
  wait_on_run impl_1
  puts "Bitstream: $dir/vivado_proj/amiba7_s07.runs/impl_1/amiba7_s07_top.bit"
}
