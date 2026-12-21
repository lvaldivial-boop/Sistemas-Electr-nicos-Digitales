## amiba7.xdc : pines de top_amiba7 (practicas P a W) en la AMIBA 7
## Spartan-7 XC7S25CSGA225-1. Pines del manual AMIBA 7 Rev B (Intesc), los
## mismos de los apendices D, I, N y O. Todo en LVCMOS33.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

## Reloj de 50 MHz
set_property -dict {PACKAGE_PIN M9 IOSTANDARD LVCMOS33} [get_ports CLK50]
create_clock -period 20.000 -name clk50 [get_ports CLK50]

## Botones PB1..PB5 (activos en alto). PB1 = reset, PB2 = paso, PB3 = aux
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

## LED1..LED8
set_property -dict {PACKAGE_PIN A12 IOSTANDARD LVCMOS33} [get_ports {LED[0]}]
set_property -dict {PACKAGE_PIN B14 IOSTANDARD LVCMOS33} [get_ports {LED[1]}]
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports {LED[2]}]
set_property -dict {PACKAGE_PIN D11 IOSTANDARD LVCMOS33} [get_ports {LED[3]}]
set_property -dict {PACKAGE_PIN G12 IOSTANDARD LVCMOS33} [get_ports {LED[4]}]
set_property -dict {PACKAGE_PIN F14 IOSTANDARD LVCMOS33} [get_ports {LED[5]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {LED[6]}]
set_property -dict {PACKAGE_PIN H13 IOSTANDARD LVCMOS33} [get_ports {LED[7]}]

## Display de 7 segmentos: SEG[0..6] = A..G, SEG[7] = punto (activos en bajo)
set_property -dict {PACKAGE_PIN R13 IOSTANDARD LVCMOS33} [get_ports {SEG[0]}]
set_property -dict {PACKAGE_PIN R12 IOSTANDARD LVCMOS33} [get_ports {SEG[1]}]
set_property -dict {PACKAGE_PIN N13 IOSTANDARD LVCMOS33} [get_ports {SEG[2]}]
set_property -dict {PACKAGE_PIN R14 IOSTANDARD LVCMOS33} [get_ports {SEG[3]}]
set_property -dict {PACKAGE_PIN M13 IOSTANDARD LVCMOS33} [get_ports {SEG[4]}]
set_property -dict {PACKAGE_PIN P12 IOSTANDARD LVCMOS33} [get_ports {SEG[5]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {SEG[6]}]
set_property -dict {PACKAGE_PIN N12 IOSTANDARD LVCMOS33} [get_ports {SEG[7]}]

## Anodos (activos en bajo): AN[3] = DP1 (izquierda) ... AN[0] = DP4
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports {AN[3]}]
set_property -dict {PACKAGE_PIN N15 IOSTANDARD LVCMOS33} [get_ports {AN[2]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS33} [get_ports {AN[1]}]
set_property -dict {PACKAGE_PIN L15 IOSTANDARD LVCMOS33} [get_ports {AN[0]}]

## UART del FT2232 (canal B, PuTTY a 115200 8N1)
set_property -dict {PACKAGE_PIN R11 IOSTANDARD LVCMOS33 PULLUP true} [get_ports UART_RXD]
set_property -dict {PACKAGE_PIN N11 IOSTANDARD LVCMOS33} [get_ports UART_TXD]

## LCD 16x2 en el puerto P5 (modo de 4 bits: D4..D7; D0..D3 y RW en 0)
## Mismos pines del apendice D. El LCD se alimenta con 5 V (ver D.5).
set_property -dict {PACKAGE_PIN H11 IOSTANDARD LVCMOS33} [get_ports LCD_RS]
set_property -dict {PACKAGE_PIN H12 IOSTANDARD LVCMOS33} [get_ports LCD_RW]
set_property -dict {PACKAGE_PIN G11 IOSTANDARD LVCMOS33} [get_ports LCD_E]
set_property -dict {PACKAGE_PIN E13 IOSTANDARD LVCMOS33} [get_ports {LCD_D[0]}]
set_property -dict {PACKAGE_PIN E14 IOSTANDARD LVCMOS33} [get_ports {LCD_D[1]}]
set_property -dict {PACKAGE_PIN E15 IOSTANDARD LVCMOS33} [get_ports {LCD_D[2]}]
set_property -dict {PACKAGE_PIN D12 IOSTANDARD LVCMOS33} [get_ports {LCD_D[3]}]
set_property -dict {PACKAGE_PIN D15 IOSTANDARD LVCMOS33} [get_ports {LCD_D[4]}]
set_property -dict {PACKAGE_PIN D13 IOSTANDARD LVCMOS33} [get_ports {LCD_D[5]}]
set_property -dict {PACKAGE_PIN C14 IOSTANDARD LVCMOS33} [get_ports {LCD_D[6]}]
set_property -dict {PACKAGE_PIN C15 IOSTANDARD LVCMOS33} [get_ports {LCD_D[7]}]

## Entradas asincronas y salidas lentas: sin analisis de tiempos
set_false_path -from [get_ports {PB[*] SW[*] UART_RXD}]
set_false_path -to   [get_ports {LED[*] SEG[*] AN[*] UART_TXD LCD_*}]
