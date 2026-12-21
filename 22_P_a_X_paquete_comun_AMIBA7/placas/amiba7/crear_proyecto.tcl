# crear_proyecto.tcl : proyecto de una practica (P a W) en la AMIBA 7
# Uso en la consola Tcl de Vivado (Windows):
#     cd C:/practicas_P_a_X/placas/amiba7
#     set practica P_logica ; set bitstream 1 ; source crear_proyecto.tcl
#     (sin 'set bitstream 1' solo crea el proyecto)
#     (o en modo batch)
#     vivado -mode batch -source crear_proyecto.tcl -tclargs Q_sumador bitstream
set dir  [file dirname [file normalize [info script]]]
set raiz [file normalize $dir/../..]
if {[info exists argv] && [llength $argv] > 0} { set practica [lindex $argv 0] }
if {![info exists practica]} { error "Define la practica: set practica Q_sumador" }

create_project -force amiba7_$practica $dir/vivado_$practica -part xc7s25csga225-1
add_files [glob $raiz/comun/*.vhd $raiz/ttl/*.vhd]
add_files [glob $raiz/$practica/*.vhd]
# Verilog de la practica (p. ej. cpu.v y ALU.v del 6502 en W_65c02)
set vs [glob -nocomplain $raiz/$practica/*.v]
if {[llength $vs] > 0} { add_files $vs }
add_files $dir/top_amiba7.vhd
# Los bancos de prueba (tb_*.vhd) van al conjunto de simulacion
foreach f [get_files -quiet *tb_*.vhd] { move_files -fileset sim_1 $f }
add_files -fileset constrs_1 $dir/amiba7.xdc
set_property top top_amiba7 [current_fileset]
update_compile_order -fileset sources_1
if {([info exists argv] && [lsearch $argv bitstream] >= 0) || [info exists bitstream]} {
  launch_runs impl_1 -to_step write_bitstream -jobs 4
  wait_on_run impl_1
  puts "Bitstream: $dir/vivado_$practica/amiba7_$practica.runs/impl_1/top_amiba7.bit"
}
