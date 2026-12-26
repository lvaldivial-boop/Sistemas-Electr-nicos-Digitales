# ============================================================================
# Memoria cache de mapeo directo (Apendice Z) para la AMIBA 7 - crea el proyecto de Vivado
# Uso, en la consola Tcl de Vivado:   cd <esta carpeta>   y   source create_project.tcl
# Despues: Run Behavioral Simulation y Generate Bitstream (ver LEEME.txt),
# o bien   source simular.tcl   y   source generar_bitstream.tcl
# ============================================================================
set proj_name cache_amiba7_top
set proj_dir  [file normalize ./vivado]
set part      xc7s25csga225-1

create_project $proj_name $proj_dir -part $part -force
set_property target_language VHDL [current_project]

add_files [glob ./src/*.vhd]
add_files -fileset constrs_1 ./constraints/amiba7_z1.xdc
add_files -fileset sim_1 [glob ./sim/*.vhd]
set_property top cache_amiba7_top [current_fileset]
set_property top tb_cache [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {200us} -objects [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Proyecto creado: $proj_dir/$proj_name.xpr"
