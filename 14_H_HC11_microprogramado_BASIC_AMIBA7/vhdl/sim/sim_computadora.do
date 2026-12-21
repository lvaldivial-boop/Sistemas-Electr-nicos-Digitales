# sim_computadora.do : simula la computadora tipo 68HC11 (monitor + BASIC) en ModelSim
# Uso, en la consola de ModelSim:   cd <carpeta vhdl/sim>   y luego   do sim_computadora.do
# Tarda unos minutos: simula ~30 ms de una CPU microprogramada a 50 MHz.
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -2008 ../microprograma_pkg.vhd ../programa_pkg.vhd
vcom -2008 ../acumulador.vhd ../registro_contador16.vhd ../registro_direcciones.vhd ../registro_estados.vhd ../upa.vhd ../camino_datos.vhd
vcom -2008 ../logica_seleccion.vhd ../memoria_microprograma.vhd ../registro_instruccion.vhd ../secuenciador.vhd ../ucc.vhd ../uci.vhd ../cpu_hc11.vhd
vcom -2008 ../lcd_hd44780.vhd ../memoria_externa.vhd ../puertos_es.vhd ../sci.vhd ../computadora.vhd
vcom -2008 tb_computadora.vhd
vsim -t ns work.tb_computadora
add wave -divider "PuTTY <-> SCI"
add wave /tb_computadora/rxd /tb_computadora/txd
add wave -radix unsigned /tb_computadora/nsal
add wave -divider "CPU"
add wave -radix hex /tb_computadora/pc /tb_computadora/a /tb_computadora/b /tb_computadora/ccr
add wave -radix hex /tb_computadora/up
add wave /tb_computadora/fin
add wave -divider "Puertos y LCD"
add wave -radix hex /tb_computadora/leds
add wave /tb_computadora/lcd_rs /tb_computadora/lcd_e
add wave -radix ascii /tb_computadora/lcd_d
add wave /tb_computadora/linea1
run -all
wave zoom full
