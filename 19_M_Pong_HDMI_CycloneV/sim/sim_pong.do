# sim_pong.do : simula la logica y el dibujo del Pong en ModelSim (rapido)
# Uso:   cd <carpeta sim>   y luego   do sim_pong.do
# Debe terminar con:  tb_pong OK: saque, paleta, rebote (spd 4), punto 0-1 y colores correctos
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog ../pong.v ../video_comun.v tb_pong.v
vsim -t ps work.tb_pong
add wave -divider "Entradas"
add wave /tb_pong/vs /tb_pong/key_n
add wave /tb_pong/dut/frame
add wave -divider "Estado del juego"
add wave -radix unsigned /tb_pong/dut/serve_wait /tb_pong/dut/pad1 /tb_pong/dut/pad2
add wave -radix unsigned /tb_pong/dut/bx /tb_pong/dut/by
add wave /tb_pong/dut/dir_x /tb_pong/dut/dir_y
add wave -radix unsigned /tb_pong/dut/spd_x /tb_pong/dut/spd_y
add wave -radix unsigned /tb_pong/dut/score1 /tb_pong/dut/score2
run -all
wave zoom full
