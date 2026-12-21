# sim_semaforo.do : simula el semaforo de la AMIBA 2 en ModelSim
# Uso: en la consola de ModelSim,  cd <carpeta sim>   y luego   do sim_semaforo.do
if {[file exists work]} { vdel -lib work -all }
vlib work
vcom -93 ../src/divisor_frec.vhd ../src/contador.vhd ../src/sm2.vhd ../src/my_components.vhd ../src/project.vhd ../src/amiba2_semaforo_top.vhd tb_semaforo.vhd
vsim -t ns work.tb_semaforo
add wave -divider "Entradas"
add wave /tb_semaforo/clk /tb_semaforo/pb1 /tb_semaforo/s1
add wave -divider "Por dentro (variante azul)"
add wave -radix unsigned /tb_semaforo/dut_a/sem/counter
add wave /tb_semaforo/dut_a/sem/U3/fstate
add wave -radix unsigned /tb_semaforo/estado_esperado
add wave -divider "D1 D2 D3: rojo, verde, azul"
add wave /tb_semaforo/r_a(0) /tb_semaforo/g_a(0) /tb_semaforo/b_a(0)
add wave /tb_semaforo/r_a(1) /tb_semaforo/g_a(1) /tb_semaforo/b_a(1)
add wave /tb_semaforo/r_a(2) /tb_semaforo/g_a(2) /tb_semaforo/b_a(2)
add wave -divider "Variante mezcla (amarillo = rojo + verde)"
add wave /tb_semaforo/r_m /tb_semaforo/g_m /tb_semaforo/b_m
run 160 us
wave zoom full
