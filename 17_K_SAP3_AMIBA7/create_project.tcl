# ============================================================================
# Crea el proyecto Vivado del SAP-3 para AMIBA 7 y genera el bitstream
# Uso (consola Tcl de Vivado):  cd C:/SAP3_AMIBA7/SAP3_Amiba7 ; source create_project.tcl
# ============================================================================
set proj_name SAP3_Amiba7
set proj_dir  [file normalize ./vivado]
set part      xc7s25csga225-1

create_project $proj_name $proj_dir -part $part -force
set_property target_language VHDL [current_project]

add_files [glob ./src/*.vhd]
add_files -fileset constrs_1 ./constraints/amiba7_sap3.xdc
add_files -fileset sim_1 [glob ./sim/*.vhd]
set_property top sap3_amiba7_top [current_fileset]
set_property top tb_sap3 [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {400ms} -objects [get_filesets sim_1]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs 4
wait_on_run synth_1
set_property STEPS.WRITE_BITSTREAM.ARGS.BIN_FILE true [get_runs impl_1]
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

puts "Bitstream: $proj_dir/$proj_name.runs/impl_1/sap3_amiba7_top.bit"
