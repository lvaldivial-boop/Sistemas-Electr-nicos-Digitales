# Simulacion del contador con LCD en ModelSim / Questa (apendice F)
# En la ventana Transcript:  cd <carpeta sim>   y luego   do sim_contador_lcd.do
# Simula 190 ms (divisor acelerado a 40 ms por "segundo"); puede tardar uno o dos minutos.
vlib work
vcom -2008 ../src/reloj_s.vhd ../src/contador_jk.vhd ../src/nuevo.vhd ../src/lcd_ctrl.vhd ../src/amiba7_contador_lcd_top.vhd tb_contador_lcd.vhd
vsim -voptargs=+acc work.tb_contador_lcd
add wave sim:/tb_contador_lcd/pb1 sim:/tb_contador_lcd/pb2
add wave -radix binary sim:/tb_contador_lcd/led
add wave -divider "Puerto P5"
add wave sim:/tb_contador_lcd/lcd_rs sim:/tb_contador_lcd/lcd_rw sim:/tb_contador_lcd/lcd_e
add wave -radix hexadecimal sim:/tb_contador_lcd/lcd_d
add wave -divider "Lo que muestra el LCD"
add wave -radix ascii sim:/tb_contador_lcd/byte_lcd
add wave sim:/tb_contador_lcd/linea1 sim:/tb_contador_lcd/linea2
add wave -radix unsigned sim:/tb_contador_lcd/cuenta_lcd
run 191 ms
wave zoom full
