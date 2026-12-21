# ============================================================================
# Crea el proyecto Vivado del SAP-1 para AMIBA 7 y genera el bitstream
# Uso (desde esta carpeta):
#   vivado -mode batch -source create_project.tcl
# o en la consola Tcl de Vivado:   cd <carpeta>; source create_project.tcl
# ============================================================================
set proj_name SAP1_Amiba7
set proj_dir  [file normalize ./vivado]
set part      xc7s25csga225-1

create_project $proj_name $proj_dir -part $part -force
set_property target_language VHDL [current_project]

add_files [glob ./src/*.vhd]
add_files -fileset constrs_1 ./constraints/amiba7_sap1.xdc
add_files -fileset sim_1 [glob ./sim/*.vhd]
set_property top sap1_amiba7_top [current_fileset]
set_property top tb_top_serial [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {120ms} -objects [get_filesets sim_1]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs 4
wait_on_run synth_1
# genera tambien un .bin (para grabar la memoria flash de la tarjeta)
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

puts "Bitstream: $proj_dir/$proj_name.runs/impl_1/sap1_amiba7_top.bit"
