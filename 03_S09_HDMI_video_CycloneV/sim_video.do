# Simulacion del generador de video 640x480 en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_9>   y luego   do sim_video.do
# Un cuadro dura 16.8 ms (420 000 pixeles de 40 ns); la simulacion tarda unos segundos.
vlib work
vcom -93 video_gen.vhd video_gen_tb.vhd
vsim -voptargs=+acc work.video_gen_tb
add wave -divider "Reloj"
add wave sim:/video_gen_tb/clk sim:/video_gen_tb/en sim:/video_gen_tb/rst_n
add wave -divider "Sincronias"
add wave sim:/video_gen_tb/hs sim:/video_gen_tb/vs sim:/video_gen_tb/de
add wave -radix hexadecimal sim:/video_gen_tb/rgb
add wave -divider "Contadores del DUT"
add wave -radix unsigned sim:/video_gen_tb/dut/h sim:/video_gen_tb/dut/v
add wave -divider "Mediciones (pixeles)"
add wave -radix unsigned sim:/video_gen_tb/n_pix sim:/video_gen_tb/n_de sim:/video_gen_tb/n_hs sim:/video_gen_tb/n_vs
run 17 ms
wave zoom full
