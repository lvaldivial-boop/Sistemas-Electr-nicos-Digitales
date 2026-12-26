# Simulacion de la DRAM con refresco (Z.3) en ModelSim
# En Transcript:  cd <esta carpeta>   y luego   do sim_dram.do
vlib work
vcom -93 dram_modelo.vhd controlador_dram.vhd prueba_dram.vhd tb_dram.vhd
vsim -voptargs=+acc work.tb_dram
add wave sim:/tb_dram/clk sim:/tb_dram/rst sim:/tb_dram/ref_en
add wave -divider "Prueba"
add wave sim:/tb_dram/dut/fase
add wave -radix unsigned sim:/tb_dram/dut/a
add wave -divider "Bus de la DRAM"
add wave sim:/tb_dram/dut/ras_n sim:/tb_dram/dut/cas_n sim:/tb_dram/dut/we_n
add wave -radix unsigned sim:/tb_dram/dut/d_addr
add wave -radix hexadecimal sim:/tb_dram/dut/d_din sim:/tb_dram/dut/d_dout
add wave -divider "Controlador"
add wave sim:/tb_dram/dut/u_ctl/estado sim:/tb_dram/dut/u_ctl/pendiente
add wave -radix unsigned sim:/tb_dram/dut/u_ctl/ref_fila
add wave -divider "Edad de las filas 0 y 15"
add wave -radix unsigned sim:/tb_dram/dut/u_dram/edad(0) sim:/tb_dram/dut/u_dram/edad(15)
add wave -divider "Resultado"
add wave -radix unsigned sim:/tb_dram/err sim:/tb_dram/nref
run 400 us
wave zoom full
