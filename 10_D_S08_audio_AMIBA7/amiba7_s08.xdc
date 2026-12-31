## Sesion 8 - Audio (DAC SPI) : AMIBA 7 (Spartan-7 XC7S25CSGA225-1), Vivado
## Pines tomados del Manual Rev B. Todo en LVCMOS33.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

## Reloj de 50 MHz (oscilador en M9)
set_property -dict {PACKAGE_PIN M9 IOSTANDARD LVCMOS33} [get_ports CLK50]
create_clock -period 20.000 -name clk50 [get_ports CLK50]

## Botones PB1..PB5 (activos en alto, pull-down). PB1 = reset
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports {PB[0]}]
set_property -dict {PACKAGE_PIN K14 IOSTANDARD LVCMOS33} [get_ports {PB[1]}]
set_property -dict {PACKAGE_PIN K15 IOSTANDARD LVCMOS33} [get_ports {PB[2]}]
set_property -dict {PACKAGE_PIN J15 IOSTANDARD LVCMOS33} [get_ports {PB[3]}]
set_property -dict {PACKAGE_PIN J12 IOSTANDARD LVCMOS33} [get_ports {PB[4]}]
## Interruptores SW1..SW8 (arriba = 1)
set_property -dict {PACKAGE_PIN B13 IOSTANDARD LVCMOS33} [get_ports {SW[0]}]
set_property -dict {PACKAGE_PIN B15 IOSTANDARD LVCMOS33} [get_ports {SW[1]}]
set_property -dict {PACKAGE_PIN E12 IOSTANDARD LVCMOS33} [get_ports {SW[2]}]
set_property -dict {PACKAGE_PIN E11 IOSTANDARD LVCMOS33} [get_ports {SW[3]}]
set_property -dict {PACKAGE_PIN F15 IOSTANDARD LVCMOS33} [get_ports {SW[4]}]
set_property -dict {PACKAGE_PIN G15 IOSTANDARD LVCMOS33} [get_ports {SW[5]}]
set_property -dict {PACKAGE_PIN G13 IOSTANDARD LVCMOS33} [get_ports {SW[6]}]
set_property -dict {PACKAGE_PIN F11 IOSTANDARD LVCMOS33} [get_ports {SW[7]}]
## LEDs 1..8 (se supone activo en alto)
set_property -dict {PACKAGE_PIN A12 IOSTANDARD LVCMOS33} [get_ports {LED[0]}]
set_property -dict {PACKAGE_PIN B14 IOSTANDARD LVCMOS33} [get_ports {LED[1]}]
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports {LED[2]}]
set_property -dict {PACKAGE_PIN D11 IOSTANDARD LVCMOS33} [get_ports {LED[3]}]
set_property -dict {PACKAGE_PIN G12 IOSTANDARD LVCMOS33} [get_ports {LED[4]}]
set_property -dict {PACKAGE_PIN F14 IOSTANDARD LVCMOS33} [get_ports {LED[5]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {LED[6]}]
set_property -dict {PACKAGE_PIN H13 IOSTANDARD LVCMOS33} [get_ports {LED[7]}]
## DAC MCP48FVB01 (SPI). Salida analogica en P4 pin 24
set_property -dict {PACKAGE_PIN A9 IOSTANDARD LVCMOS33} [get_ports DAC_SCLK]
set_property -dict {PACKAGE_PIN A11 IOSTANDARD LVCMOS33} [get_ports DAC_CS_N]
set_property -dict {PACKAGE_PIN A8 IOSTANDARD LVCMOS33} [get_ports DAC_SDI]

## Entradas asincronas (botones, interruptores, UART): sin analisis de tiempos
set_false_path -from [get_ports {PB[*] SW[*]}]
