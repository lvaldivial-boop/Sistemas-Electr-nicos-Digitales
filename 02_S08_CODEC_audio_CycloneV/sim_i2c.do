# Simulacion del maestro I2C en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_8>   y luego   do sim_i2c.do
vlib work
vcom -93 i2c_wr.vhd i2c_wr_tb.vhd
vsim -voptargs=+acc work.i2c_wr_tb
add wave -divider "Control"
add wave sim:/i2c_wr_tb/rst_n sim:/i2c_wr_tb/start sim:/i2c_wr_tb/busy
add wave -radix hexadecimal sim:/i2c_wr_tb/word
add wave -divider "Bus I2C"
add wave sim:/i2c_wr_tb/scl sim:/i2c_wr_tb/sda
add wave sim:/i2c_wr_tb/sda_s
add wave -divider "Resultado"
add wave sim:/i2c_wr_tb/ack_err
add wave -radix hexadecimal sim:/i2c_wr_tb/capt
add wave sim:/i2c_wr_tb/dut/state
add wave -radix unsigned sim:/i2c_wr_tb/dut/bitn
run 1200 us
wave zoom full
