# Simulacion de la cache (Z.1) en ModelSim
# En Transcript:  cd <esta carpeta>   y luego   do sim_cache.do
vlib work
vcom -93 mem_lenta.vhd cache_dm.vhd gen_trazas.vhd sistema_cache.vhd tb_cache.vhd
vsim -voptargs=+acc work.tb_cache
add wave sim:/tb_cache/clk sim:/tb_cache/rst sim:/tb_cache/patron
add wave -divider "Procesador"
add wave -radix unsigned sim:/tb_cache/addr
add wave sim:/tb_cache/ack
add wave -radix hexadecimal sim:/tb_cache/data
add wave -divider "Cache"
add wave sim:/tb_cache/dut/u_cache/estado sim:/tb_cache/dut/u_cache/acierto sim:/tb_cache/dut/u_cache/fallo
add wave -radix unsigned sim:/tb_cache/dut/u_cache/idx
add wave -divider "Memoria lenta"
add wave sim:/tb_cache/dut/u_mem/mem_req sim:/tb_cache/dut/u_mem/mem_ack
add wave -divider "Contadores"
add wave -radix unsigned sim:/tb_cache/h sim:/tb_cache/m sim:/tb_cache/c
run 200 us
wave zoom full
