# Simulacion de la sesion 11 en la AMIBA 7 (apendice D) en ModelSim / Questa
# En la ventana Transcript:  cd <esta carpeta>   y luego   do sim_amiba7_lcd.do
# Son unos 60 ms simulados (50 ms de espera inicial); tarda unos segundos.
vlib work
vcom -2008 lcd_ctrl.vhd lcd_top.vhd amiba7_s11_top.vhd amiba7_lcd_tb.vhd
vsim -voptargs=+acc work.amiba7_lcd_tb
add wave sim:/amiba7_lcd_tb/pb sim:/amiba7_lcd_tb/sw sim:/amiba7_lcd_tb/led
add wave -divider "Puerto P5"
add wave sim:/amiba7_lcd_tb/lcd_rs sim:/amiba7_lcd_tb/lcd_rw sim:/amiba7_lcd_tb/lcd_e
add wave -radix hexadecimal sim:/amiba7_lcd_tb/lcd_d8
add wave -divider "Bytes recibidos por el modelo del LCD"
add wave -radix hexadecimal sim:/amiba7_lcd_tb/byte_lcd
add wave -radix ascii sim:/amiba7_lcd_tb/byte_lcd
add wave -radix unsigned sim:/amiba7_lcd_tb/n_bytes
run 62 ms
wave zoom full
