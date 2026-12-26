# Compila todos los archivos de src/ (incluido el top de la AMIBA 7) para
# revisar que no haya errores de sintaxis. No simula: para eso use sim_risc.do.
# Uso: File > Change Directory... a la carpeta Z4_risc_amiba7; en Transcript:  do compilar_todo.do
if {[runStatus] ne "nodesign"} { quit -sim }
if {[file exists work]} { vdel -lib work -all }
vlib work
vmap work work
vcom -93 -work work src/sap1_util_pkg.vhd src/lcd_texto_pkg.vhd src/valor7seg.vhd src/display7seg.vhd src/boton_pulso.vhd src/lcd_hd44780.vhd src/programa_pkg.vhd src/risc8.vhd src/risc_amiba7_top.vhd sim/tb_risc.vhd
echo "Compilacion terminada: revise que no haya mensajes ** Error en Transcript"
