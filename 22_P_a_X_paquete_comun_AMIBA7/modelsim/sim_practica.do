# sim_practica.do : simula el banco de pruebas de una practica (P a V) en ModelSim
# En la ventana Transcript:
#     cd C:/practicas_P_a_X/modelsim
#     do sim_practica.do P_logica        (o Q_sumador, R_registros, S_555, ...)
# Debe terminar con "PRACTICA x: TODO CORRECTO". Si se abre una ventana de codigo
# al terminar, es normal.
catch {quit -sim}
set p $1
quietly set r ..
if {[file exists work]} { vdel -all -lib work }
vlib work
vcom -93 $r/comun/antirrebote.vhd $r/comun/display_hex4.vhd $r/comun/hex7seg.vhd \
         $r/comun/lcd_ctrl.vhd $r/comun/lcd_texto.vhd \
         $r/comun/uart_tx.vhd $r/comun/uart_rx.vhd $r/comun/uart_cola.vhd
vcom -93 $r/ttl/mem_pkg.vhd $r/ttl/eeprom_contenido.vhd $r/ttl/ttl_compuertas.vhd \
         $r/ttl/ttl_flipflops.vhd $r/ttl/ttl_msi.vhd $r/ttl/ttl_memorias.vhd \
         $r/ttl/ne555.vhd $r/ttl/bus_8.vhd
vcom -93 $r/$p/nucleo.vhd $r/$p/tb_nucleo.vhd
vsim -voptargs=+acc work.tb_nucleo
if {$p eq "V_ram"} {
  foreach k {0 1} {
    add wave -divider "g($k): USAR_289 = $k"
    add wave -radix binary sim:/tb_nucleo/g($k)/sw
    add wave sim:/tb_nucleo/g($k)/paso sim:/tb_nucleo/g($k)/aux
    add wave -radix hexadecimal sim:/tb_nucleo/g($k)/led sim:/tb_nucleo/g($k)/hex
    catch {add wave -radix ascii sim:/tb_nucleo/g($k)/dut/lcd1 sim:/tb_nucleo/g($k)/dut/lcd2}
  }
} else {
add wave sim:/tb_nucleo/rst
add wave -radix binary sim:/tb_nucleo/sw
add wave sim:/tb_nucleo/paso sim:/tb_nucleo/aux
add wave -radix binary sim:/tb_nucleo/led
add wave -radix hexadecimal sim:/tb_nucleo/hex
add wave sim:/tb_nucleo/alarma
add wave -divider "Dentro de nucleo"
catch {add wave -radix unsigned sim:/tb_nucleo/dut/modo}
if {$p eq "P_logica"} {
  add wave sim:/tb_nucleo/dut/s_nand sim:/tb_nucleo/dut/c_nand sim:/tb_nucleo/dut/s_ref sim:/tb_nucleo/dut/c_ref
  add wave -radix binary sim:/tb_nucleo/dut/cnt_asin sim:/tb_nucleo/dut/cnt_sinc
  add wave sim:/tb_nucleo/dut/est
  add wave -radix binary sim:/tb_nucleo/dut/hist
}
add wave -divider "Texto del LCD"
catch {add wave -radix ascii sim:/tb_nucleo/dut/lcd1 sim:/tb_nucleo/dut/lcd2}
}
run -all
wave zoom full
