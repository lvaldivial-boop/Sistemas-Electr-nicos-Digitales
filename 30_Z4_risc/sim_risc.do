# Simulacion del RISC-8 (Z.4) en ModelSim
# En Transcript:  cd <esta carpeta>   y luego   do sim_risc.do
vlib work
vcom -93 programa_pkg.vhd risc8.vhd tb_risc.vhd
vsim -voptargs=+acc work.tb_risc
add wave sim:/tb_risc/clk sim:/tb_risc/rst
add wave -divider "Busqueda"
add wave -radix unsigned sim:/tb_risc/dut/pc
add wave -radix hexadecimal sim:/tb_risc/dut/ir
add wave -radix hexadecimal sim:/tb_risc/dut/op
add wave -divider "Registros"
add wave -radix unsigned sim:/tb_risc/dut/R
add wave -divider "Resultado"
add wave -radix unsigned sim:/tb_risc/res sim:/tb_risc/cyc
add wave sim:/tb_risc/halt
run 1 us
wave zoom full
