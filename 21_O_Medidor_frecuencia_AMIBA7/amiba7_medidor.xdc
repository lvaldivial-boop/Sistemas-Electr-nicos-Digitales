## amiba7_medidor.xdc : medidor de frecuencia del reloj 555 (apendice O)
## Spartan-7 XC7S25CSGA225-1. Pines del manual AMIBA 7 Rev B (Intesc), los mismos
## que ya funcionaron en los apendices F y N. Todo en LVCMOS33.
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]

## Reloj de 50 MHz
set_property -dict {PACKAGE_PIN M9 IOSTANDARD LVCMOS33} [get_ports CLK50]
create_clock -period 20.000 -name clk50 [get_ports CLK50]

## PB1 del joystick (pull-down, 1 al presionar): reset
set_property -dict {PACKAGE_PIN K13 IOSTANDARD LVCMOS33} [get_ports PB1]

## Entradas desde la protoboard (puerto P1, con divisor 10 k / 33 k; GND en el pin 3)
set_property -dict {PACKAGE_PIN R5 IOSTANDARD LVCMOS33} [get_ports CLK_IN] ;# P1 pin 4, GPIO0
set_property -dict {PACKAGE_PIN N2 IOSTANDARD LVCMOS33} [get_ports SEL_IN] ;# P1 pin 5, GPIO1

## LED1..LED8 -> LED[0]..LED[7]
set_property -dict {PACKAGE_PIN A12 IOSTANDARD LVCMOS33} [get_ports {LED[0]}]
set_property -dict {PACKAGE_PIN B14 IOSTANDARD LVCMOS33} [get_ports {LED[1]}]
set_property -dict {PACKAGE_PIN C13 IOSTANDARD LVCMOS33} [get_ports {LED[2]}]
set_property -dict {PACKAGE_PIN D11 IOSTANDARD LVCMOS33} [get_ports {LED[3]}]
set_property -dict {PACKAGE_PIN G12 IOSTANDARD LVCMOS33} [get_ports {LED[4]}]
set_property -dict {PACKAGE_PIN F14 IOSTANDARD LVCMOS33} [get_ports {LED[5]}]
set_property -dict {PACKAGE_PIN G14 IOSTANDARD LVCMOS33} [get_ports {LED[6]}]
set_property -dict {PACKAGE_PIN H13 IOSTANDARD LVCMOS33} [get_ports {LED[7]}]

## Display: SEG[0..6] = A..G, SEG[7] = punto (activos en bajo)
set_property -dict {PACKAGE_PIN R13 IOSTANDARD LVCMOS33} [get_ports {SEG[0]}]
set_property -dict {PACKAGE_PIN R12 IOSTANDARD LVCMOS33} [get_ports {SEG[1]}]
set_property -dict {PACKAGE_PIN N13 IOSTANDARD LVCMOS33} [get_ports {SEG[2]}]
set_property -dict {PACKAGE_PIN R14 IOSTANDARD LVCMOS33} [get_ports {SEG[3]}]
set_property -dict {PACKAGE_PIN M13 IOSTANDARD LVCMOS33} [get_ports {SEG[4]}]
set_property -dict {PACKAGE_PIN P12 IOSTANDARD LVCMOS33} [get_ports {SEG[5]}]
set_property -dict {PACKAGE_PIN P14 IOSTANDARD LVCMOS33} [get_ports {SEG[6]}]
set_property -dict {PACKAGE_PIN N12 IOSTANDARD LVCMOS33} [get_ports {SEG[7]}]

## Anodos (activos en bajo): AN[3] = DP1 ... AN[0] = DP4
set_property -dict {PACKAGE_PIN P15 IOSTANDARD LVCMOS33} [get_ports {AN[3]}]
set_property -dict {PACKAGE_PIN N15 IOSTANDARD LVCMOS33} [get_ports {AN[2]}]
set_property -dict {PACKAGE_PIN M15 IOSTANDARD LVCMOS33} [get_ports {AN[1]}]
set_property -dict {PACKAGE_PIN L15 IOSTANDARD LVCMOS33} [get_ports {AN[0]}]

## LCD 16x2 en el puerto P5 (modo de 4 bits; RW siempre en 0)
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

## Entradas asincronas y salidas lentas: sin requisitos de tiempo
set_false_path -from [get_ports {PB1 CLK_IN SEL_IN}]
set_false_path -to [get_ports {LED[*] SEG[*] AN[*] LCD_*}]
