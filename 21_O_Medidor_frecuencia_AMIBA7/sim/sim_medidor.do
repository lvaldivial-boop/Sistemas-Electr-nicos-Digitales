# Simulacion del medidor de frecuencia en ModelSim (apendice O)
# En la ventana Transcript:  cd <carpeta sim>   y luego   do sim_medidor.do
# 1) medidor_tb : 400 Hz 70 %, 481 Hz 66.6 % y falta de senal (unos 35 ms simulados)
vlib work
vcom -2008 ../src/divisor_seq.vhd ../src/medidor_frecuencia.vhd medidor_tb.vhd
vsim -voptargs=+acc work.medidor_tb
add wave sim:/medidor_tb/rst sim:/medidor_tb/sig sim:/medidor_tb/sig_s
add wave -divider "Medicion reciproca"
add wave -radix unsigned sim:/medidor_tb/dut/cnt sim:/medidor_tb/dut/per sim:/medidor_tb/dut/alt
add wave sim:/medidor_tb/dut/ini_div sim:/medidor_tb/dut/listo_f
add wave -divider "Resultados"
add wave -radix unsigned sim:/medidor_tb/f_cent sim:/medidor_tb/duty_dec
add wave sim:/medidor_tb/sin_senal sim:/medidor_tb/nuevo
run -all
wave zoom full
