# crear_proyecto.tcl : proyecto de una practica (P a W) para top_de10lite
# Uso, desde la carpeta placas/de10lite:
#     quartus_sh -t crear_proyecto.tcl Q_sumador
#     quartus_sh --flow compile top_de10lite
# (en la interfaz grafica: Tools > Tcl Scripts, con la variable practica definida)
package require ::quartus::project
set dir  [file dirname [file normalize [info script]]]
set raiz [file normalize $dir/../..]
if {[info exists quartus(args)] && [llength $quartus(args)] > 0} {
  set practica [lindex $quartus(args) 0]
} elseif {[info exists argv] && [llength $argv] > 0} {
  set practica [lindex $argv 0]
}
if {![info exists practica]} { error "Indica la practica, por ejemplo Q_sumador" }

project_new -overwrite -revision top_de10lite top_de10lite
source $dir/top_de10lite.qsf
foreach f [concat [glob $raiz/comun/*.vhd] [glob $raiz/ttl/*.vhd] \
                  [glob $raiz/$practica/*.vhd]] {
  if {![string match *tb_* [file tail $f]]} {
    set_global_assignment -name VHDL_FILE $f
  }
}
foreach f [glob -nocomplain $raiz/$practica/*.v] {
  set_global_assignment -name VERILOG_FILE $f
}
set_global_assignment -name VHDL_FILE $dir/top_de10lite.vhd
project_close
puts "Proyecto top_de10lite creado con la practica $practica"
