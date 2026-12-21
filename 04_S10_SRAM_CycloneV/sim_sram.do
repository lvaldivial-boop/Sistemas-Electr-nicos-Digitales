# Simulacion del controlador de la SRAM en ModelSim / Questa
# En la ventana Transcript:  cd <carpeta de sesion_10>   y luego   do sim_sram.do
vlib work
vcom -93 sram_ctrl.vhd sram_ctrl_tb.vhd
vsim -voptargs=+acc work.sram_ctrl_tb
add wave -divider "Peticion"
add wave sim:/sram_ctrl_tb/clk sim:/sram_ctrl_tb/req sim:/sram_ctrl_tb/we sim:/sram_ctrl_tb/done
add wave -radix unsigned sim:/sram_ctrl_tb/addr
add wave -radix hexadecimal sim:/sram_ctrl_tb/wdata sim:/sram_ctrl_tb/rdata
add wave -divider "Controlador"
add wave sim:/sram_ctrl_tb/dut/state
add wave -divider "Bus de la SRAM"
add wave -radix unsigned sim:/sram_ctrl_tb/sram_a
add wave -radix hexadecimal sim:/sram_ctrl_tb/sram_d
add wave sim:/sram_ctrl_tb/ce_n sim:/sram_ctrl_tb/oe_n sim:/sram_ctrl_tb/we_n
run 4 us
wave zoom full
