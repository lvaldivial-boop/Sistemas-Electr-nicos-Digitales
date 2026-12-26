## 28_Z2_memoria_virtual: restricciones para la AMIBA 7 (INTESC), FPGA xc7s25csga225-1
## Pines del Manual AMIBA 7 Rev B, los mismos del SAP-1 del manual (Apendice I).

## Reloj 50 MHz
set_property -dict { PACKAGE_PIN M9  IOSTANDARD LVCMOS33 } [get_ports clk_50]
create_clock -name sys_clk -period 20.000 -waveform {0 10} [get_ports clk_50]

## Interruptores  (sw(7)=SW1 ... sw(0)=SW8)
set_property -dict { PACKAGE_PIN B13 IOSTANDARD LVCMOS33 } [get_ports {sw[7]}]
set_property -dict { PACKAGE_PIN B15 IOSTANDARD LVCMOS33 } [get_ports {sw[6]}]
set_property -dict { PACKAGE_PIN E12 IOSTANDARD LVCMOS33 } [get_ports {sw[5]}]
set_property -dict { PACKAGE_PIN E11 IOSTANDARD LVCMOS33 } [get_ports {sw[4]}]
set_property -dict { PACKAGE_PIN F15 IOSTANDARD LVCMOS33 } [get_ports {sw[3]}]
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports {sw[2]}]
set_property -dict { PACKAGE_PIN G13 IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
set_property -dict { PACKAGE_PIN F11 IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]

## Botones (resistencia de bajada, '1' al oprimir)  pb(0)=PB1 ... pb(4)=PB5
set_property -dict { PACKAGE_PIN K13 IOSTANDARD LVCMOS33 } [get_ports {pb[0]}]
set_property -dict { PACKAGE_PIN K14 IOSTANDARD LVCMOS33 } [get_ports {pb[1]}]
set_property -dict { PACKAGE_PIN K15 IOSTANDARD LVCMOS33 } [get_ports {pb[2]}]
set_property -dict { PACKAGE_PIN J15 IOSTANDARD LVCMOS33 } [get_ports {pb[3]}]
set_property -dict { PACKAGE_PIN J12 IOSTANDARD LVCMOS33 } [get_ports {pb[4]}]

## LEDs  (led(7)=LED1 ... led(0)=LED8)
set_property -dict { PACKAGE_PIN A12 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]
set_property -dict { PACKAGE_PIN B14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]
set_property -dict { PACKAGE_PIN C13 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]
set_property -dict { PACKAGE_PIN D11 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]
set_property -dict { PACKAGE_PIN G12 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]
set_property -dict { PACKAGE_PIN F14 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN G14 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN H13 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]

## Display de 7 segmentos (anodo comun, activo en bajo)  seg(0)=a ... seg(6)=g
set_property -dict { PACKAGE_PIN R13 IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]
set_property -dict { PACKAGE_PIN R12 IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]
set_property -dict { PACKAGE_PIN N13 IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]
set_property -dict { PACKAGE_PIN M13 IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]
set_property -dict { PACKAGE_PIN P12 IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]
set_property -dict { PACKAGE_PIN N12 IOSTANDARD LVCMOS33 } [get_ports dot]

## Anodos  an(0)=DP1 (izquierda) ... an(3)=DP4
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports {an[0]}]
set_property -dict { PACKAGE_PIN N15 IOSTANDARD LVCMOS33 } [get_ports {an[1]}]
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports {an[2]}]
set_property -dict { PACKAGE_PIN L15 IOSTANDARD LVCMOS33 } [get_ports {an[3]}]

## LCD 16x2 - puerto P5 (bus de 8 bits; RW siempre en 0)
set_property -dict { PACKAGE_PIN H11 IOSTANDARD LVCMOS33 } [get_ports lcd_rs]
set_property -dict { PACKAGE_PIN H12 IOSTANDARD LVCMOS33 } [get_ports lcd_rw]
set_property -dict { PACKAGE_PIN G11 IOSTANDARD LVCMOS33 } [get_ports lcd_e]
set_property -dict { PACKAGE_PIN E13 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[0]}]
set_property -dict { PACKAGE_PIN E14 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[1]}]
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[2]}]
set_property -dict { PACKAGE_PIN D12 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[3]}]
set_property -dict { PACKAGE_PIN D15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[4]}]
set_property -dict { PACKAGE_PIN D13 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[5]}]
set_property -dict { PACKAGE_PIN C14 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[6]}]
set_property -dict { PACKAGE_PIN C15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[7]}]

## Las lineas de la LCD se leen cada ~100 us y solo cambian al terminar la prueba:
## no hace falta que la conversion a decimal quepa en un ciclo de 20 ns.
set_false_path -to [get_cells -hierarchical -filter {NAME =~ *l1v_reg*}]
set_false_path -to [get_cells -hierarchical -filter {NAME =~ *l2v_reg*}]

## Configuracion
set_property CFGBVS VCCO        [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
