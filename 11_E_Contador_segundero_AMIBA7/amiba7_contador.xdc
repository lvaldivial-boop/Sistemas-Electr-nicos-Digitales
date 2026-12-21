## Segundero con contador binario : AMIBA 7 (Spartan-7 XC7S25CSGA225-1), Vivado
## Pines tomados del Manual Rev B. Todo en LVCMOS33.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
## Reloj de 50 MHz (oscilador en M9)
set_property -dict {PACKAGE_PIN M9 IOSTANDARD LVCMOS33} [get_ports CLK50]
create_clock -period 20.000 -name clk50 [get_ports CLK50]
## PB1 = reset (activo en alto)
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports PB1]
## LED1..LED8 : LED[6:0] = conteo, LED[7] = pulso
set_property -dict {PACKAGE_PIN A12 IOSTANDARD LVCMOS33} [get_ports {LED[0]}]
set_property -dict {PACKAGE_PIN B14 IOSTANDARD LVCMOS33} [get_ports {LED[1]}]
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports {LED[2]}]
set_property -dict {PACKAGE_PIN D11 IOSTANDARD LVCMOS33} [get_ports {LED[3]}]
set_property -dict {PACKAGE_PIN G12 IOSTANDARD LVCMOS33} [get_ports {LED[4]}]
set_property -dict {PACKAGE_PIN F14 IOSTANDARD LVCMOS33} [get_ports {LED[5]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {LED[6]}]
set_property -dict {PACKAGE_PIN H13 IOSTANDARD LVCMOS33} [get_ports {LED[7]}]
