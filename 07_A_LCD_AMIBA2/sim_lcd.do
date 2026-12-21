# Simulacion del controlador LCD 16x2 en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_11>   y luego   do sim_lcd.do
# Son unos 60 ms simulados (50 ms de espera inicial); tarda unos segundos.
vlib work
vcom -93 lcd_ctrl.vhd lcd_ctrl_tb.vhd
vsim -voptargs=+acc work.lcd_ctrl_tb
add wave sim:/lcd_ctrl_tb/rst_n
add wave -divider "LCD"
add wave sim:/lcd_ctrl_tb/lcd_rs sim:/lcd_ctrl_tb/lcd_e
add wave -radix hexadecimal sim:/lcd_ctrl_tb/lcd_d
add wave -divider "Bytes recibidos por el modelo"
add wave -radix hexadecimal sim:/lcd_ctrl_tb/byte_lcd
add wave -radix ascii sim:/lcd_ctrl_tb/byte_lcd
add wave -radix unsigned sim:/lcd_ctrl_tb/n_bytes
add wave -divider "Controlador"
add wave sim:/lcd_ctrl_tb/dut/st
add wave -radix unsigned sim:/lcd_ctrl_tb/dut/idx
add wave sim:/lcd_ctrl_tb/dut/en_init
run 62 ms
wave zoom full
