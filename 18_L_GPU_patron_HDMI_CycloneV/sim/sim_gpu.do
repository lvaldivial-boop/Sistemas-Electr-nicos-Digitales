# sim_gpu.do : simula la GPU paso 1 en ModelSim (Verilog)
# Uso:   cd <carpeta sim>   y luego   do sim_gpu.do
# Simula unos 34 ms (dos cuadros de video); tarda un poco.
# Debe terminar con:  tb_gpu_paso1 OK: 640x480 (800x525), DE 307200, 8 barras, I2C 72 D6 C0, LEDG1 encendido
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog ../gpu_paso1.v tb_gpu_paso1.v
vsim -t ps work.tb_gpu_paso1
add wave -divider "Video"
add wave /tb_gpu_paso1/tx_clk /tb_gpu_paso1/hs /tb_gpu_paso1/vs /tb_gpu_paso1/de
add wave -radix hex /tb_gpu_paso1/d
add wave -radix unsigned /tb_gpu_paso1/dut/u_tim/x /tb_gpu_paso1/dut/u_tim/y
add wave -radix unsigned /tb_gpu_paso1/dut/u_pat/frame
add wave -divider "I2C al ADV7513"
add wave /tb_gpu_paso1/scl /tb_gpu_paso1/sda
add wave -radix unsigned /tb_gpu_paso1/dut/u_cfg/idx
add wave /tb_gpu_paso1/ledg
run -all
wave zoom full
