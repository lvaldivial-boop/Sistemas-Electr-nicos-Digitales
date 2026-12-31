# crear_proyecto.tcl : apendice AA en la AMIBA 7 (Spartan-7 XC7S25CSGA225-1)
# Uso en Vivado: Tools > Run Tcl Script... y elegir este archivo.
set dir [file normalize [file dirname [info script]]]
create_project -force param_elec $dir/vivado_proj -part xc7s25csga225-1
set_property target_language VHDL [current_project]
add_files -norecurse [list $dir/param_elec.vhd]
add_files -fileset constrs_1 -norecurse [list $dir/param_elec.xdc]
add_files -fileset sim_1 -norecurse [list $dir/tb_param_elec.vhd]
set_property top param_elec [get_filesets sources_1]
set_property top tb [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

launch_runs impl_1 -to_step write_bitstream
wait_on_run impl_1
set bit $dir/vivado_proj/param_elec.runs/impl_1/param_elec.bit
if {[file exists $bit]} {
  file copy -force $bit $dir/param_elec.bit
  puts "LISTO: se genero param_elec.bit"
} else {
  puts "ERROR: no se genero el bitstream. Revisa la pestana Messages."
}
