# sim_refresco.do : simula el controlador de la maquina dispensadora (rapido)
# Uso:   cd <carpeta sim>   y luego   do sim_refresco.do
# Debe terminar con:  tb_controlador OK: 30, 35, 50 y 75 c con cambio de 0, 5, 20 y 45 c
if {[file exists work]} { vdel -lib work -all }
vlib work
vlog ../src/controlador.v ../src/modulos.v ../src/tb_controlador.v
vsim -t ps work.tb_controlador
add wave -divider "Moneda"
add wave /tb_controlador/mp
add wave -radix unsigned /tb_controlador/w
add wave -divider "Controlador"
add wave -radix unsigned /tb_controlador/estado /tb_controlador/sum /tb_controlador/cambio
add wave -divider "Solicitud y aviso"
add wave /tb_controlador/sl /tb_controlador/ok /tb_controlador/sn /tb_controlador/ya
run -all
wave zoom full
