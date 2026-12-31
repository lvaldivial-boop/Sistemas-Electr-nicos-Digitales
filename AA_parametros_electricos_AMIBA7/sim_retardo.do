# ModelSim: File > Change Directory a esta carpeta y luego: do sim_retardo.do
if {[file exists work]} { vdel -all }
vlib work
vcom -93 tb_retardo_74ls04.vhd
vsim -t 1ps work.tb_retardo
add wave -label Entrada /tb_retardo/entrada
add wave -label Salida_tipica /tb_retardo/tip(5)
add wave -label Salida_maxima /tb_retardo/max(5)
add wave -label Cadena_tipica -expand /tb_retardo/tip
run 2600 ns
wave zoom range 480ns 620ns
