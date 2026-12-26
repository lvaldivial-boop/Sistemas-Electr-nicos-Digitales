# Simulacion de la memoria virtual (Z.2) en ModelSim
# En Transcript:  cd <esta carpeta>   y luego   do sim_vm.do
vlib work
vcom -93 memoria_virtual.vhd gen_vm.vhd sistema_vm.vhd tb_vm.vhd
vsim -voptargs=+acc work.tb_vm
add wave sim:/tb_vm/clk sim:/tb_vm/rst sim:/tb_vm/patron
add wave -divider "Acceso"
add wave -radix hexadecimal sim:/tb_vm/va sim:/tb_vm/d
add wave sim:/tb_vm/ack
add wave -divider "MMU"
add wave sim:/tb_vm/dut/u_vm/estado
add wave -radix unsigned sim:/tb_vm/dut/u_vm/vpn sim:/tb_vm/dut/u_vm/paddr
add wave sim:/tb_vm/dut/u_vm/tlb_v
add wave -radix unsigned sim:/tb_vm/dut/u_vm/tlb_vpn sim:/tb_vm/dut/u_vm/marco_pag
add wave sim:/tb_vm/dut/u_vm/pt_valido
add wave -divider "Contadores"
add wave -radix unsigned sim:/tb_vm/th sim:/tb_vm/tm sim:/tb_vm/pf sim:/tb_vm/cyc
run 400 us
wave zoom full
