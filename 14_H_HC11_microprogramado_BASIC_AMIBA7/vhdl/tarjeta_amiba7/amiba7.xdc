## ===========================================================================
##  amiba7.xdc  -  Restricciones para la tarjeta AMIBA 7 (INTESC) en Vivado
##  FPGA: XC7S25-CSGA225-1 (Spartan-7)          top: top_amiba7
##  Pines tomados del "Manual de AMIBA 7 Rev B" (25-sep-2026), tablas 4-7, 3.
## ===========================================================================

## ---- Configuración (banco 0 a 3.3 V)
set_property CFGBVS VCCO        [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

## ---- Oscilador de 50 MHz (sección 5.2)
set_property -dict { PACKAGE_PIN M9  IOSTANDARD LVCMOS33 } [get_ports clk_50mhz]
create_clock -name clk50 -period 20.000 -waveform {0.000 10.000} [get_ports clk_50mhz]

## ---- Joystick digital (tabla 6) - pull-down, '1' al accionar
set_property -dict { PACKAGE_PIN K13 IOSTANDARD LVCMOS33 } [get_ports {joy[1]}]  ;# PB1 arriba    -> IRQ
set_property -dict { PACKAGE_PIN K14 IOSTANDARD LVCMOS33 } [get_ports {joy[2]}]  ;# PB2 izquierda -> modo
set_property -dict { PACKAGE_PIN K15 IOSTANDARD LVCMOS33 } [get_ports {joy[3]}]  ;# PB3 abajo     -> XIRQ
set_property -dict { PACKAGE_PIN J15 IOSTANDARD LVCMOS33 } [get_ports {joy[4]}]  ;# PB4 derecha   -> paso
set_property -dict { PACKAGE_PIN J12 IOSTANDARD LVCMOS33 } [get_ports {joy[5]}]  ;# PB5 centro    -> reset

## ---- Switches SW1..SW8 (tabla 5) -> PORTC bits 0..7, '1' = arriba
set_property -dict { PACKAGE_PIN B13 IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]   ;# SW1
set_property -dict { PACKAGE_PIN B15 IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]   ;# SW2
set_property -dict { PACKAGE_PIN E12 IOSTANDARD LVCMOS33 } [get_ports {sw[2]}]   ;# SW3
set_property -dict { PACKAGE_PIN E11 IOSTANDARD LVCMOS33 } [get_ports {sw[3]}]   ;# SW4
set_property -dict { PACKAGE_PIN F15 IOSTANDARD LVCMOS33 } [get_ports {sw[4]}]   ;# SW5
set_property -dict { PACKAGE_PIN G15 IOSTANDARD LVCMOS33 } [get_ports {sw[5]}]   ;# SW6
set_property -dict { PACKAGE_PIN G13 IOSTANDARD LVCMOS33 } [get_ports {sw[6]}]   ;# SW7
set_property -dict { PACKAGE_PIN F11 IOSTANDARD LVCMOS33 } [get_ports {sw[7]}]   ;# SW8

## ---- LEDs de propósito general LED1..LED8 (tabla 4) <- PORTA, activos en alto
set_property -dict { PACKAGE_PIN A12 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]  ;# LED1
set_property -dict { PACKAGE_PIN B14 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]  ;# LED2
set_property -dict { PACKAGE_PIN C13 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]  ;# LED3
set_property -dict { PACKAGE_PIN D11 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]  ;# LED4
set_property -dict { PACKAGE_PIN G12 IOSTANDARD LVCMOS33 } [get_ports {led[4]}]  ;# LED5
set_property -dict { PACKAGE_PIN F14 IOSTANDARD LVCMOS33 } [get_ports {led[5]}]  ;# LED6
set_property -dict { PACKAGE_PIN G14 IOSTANDARD LVCMOS33 } [get_ports {led[6]}]  ;# LED7
set_property -dict { PACKAGE_PIN H13 IOSTANDARD LVCMOS33 } [get_ports {led[7]}]  ;# LED8

## ---- Display de 7 segmentos, ánodo común, activos en bajo (tabla 7)
set_property -dict { PACKAGE_PIN R13 IOSTANDARD LVCMOS33 } [get_ports {seg[0]}]  ;# A
set_property -dict { PACKAGE_PIN R12 IOSTANDARD LVCMOS33 } [get_ports {seg[1]}]  ;# B
set_property -dict { PACKAGE_PIN N13 IOSTANDARD LVCMOS33 } [get_ports {seg[2]}]  ;# C
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports {seg[3]}]  ;# D
set_property -dict { PACKAGE_PIN M13 IOSTANDARD LVCMOS33 } [get_ports {seg[4]}]  ;# E
set_property -dict { PACKAGE_PIN P12 IOSTANDARD LVCMOS33 } [get_ports {seg[5]}]  ;# F
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports {seg[6]}]  ;# G
set_property -dict { PACKAGE_PIN N12 IOSTANDARD LVCMOS33 } [get_ports {seg[7]}]  ;# PD (punto)
set_property -dict { PACKAGE_PIN P15 IOSTANDARD LVCMOS33 } [get_ports {an[3]}]   ;# DP1 (izquierdo)
set_property -dict { PACKAGE_PIN N15 IOSTANDARD LVCMOS33 } [get_ports {an[2]}]   ;# DP2
set_property -dict { PACKAGE_PIN M15 IOSTANDARD LVCMOS33 } [get_ports {an[1]}]   ;# DP3
set_property -dict { PACKAGE_PIN L15 IOSTANDARD LVCMOS33 } [get_ports {an[0]}]   ;# DP4 (derecho)

## ---- Matriz LED 5x5, filas y columnas activas en bajo (tabla 3)
set_property -dict { PACKAGE_PIN R9  IOSTANDARD LVCMOS33 } [get_ports {mat_fila[1]}]  ;# LED ROW 1
set_property -dict { PACKAGE_PIN N8  IOSTANDARD LVCMOS33 } [get_ports {mat_fila[2]}]  ;# LED ROW 2
set_property -dict { PACKAGE_PIN R8  IOSTANDARD LVCMOS33 } [get_ports {mat_fila[3]}]  ;# LED ROW 3
set_property -dict { PACKAGE_PIN P7  IOSTANDARD LVCMOS33 } [get_ports {mat_fila[4]}]  ;# LED ROW 4
set_property -dict { PACKAGE_PIN R7  IOSTANDARD LVCMOS33 } [get_ports {mat_fila[5]}]  ;# LED ROW 5
set_property -dict { PACKAGE_PIN P10 IOSTANDARD LVCMOS33 } [get_ports {mat_col[1]}]   ;# LED COL 1
set_property -dict { PACKAGE_PIN N9  IOSTANDARD LVCMOS33 } [get_ports {mat_col[2]}]   ;# LED COL 2
set_property -dict { PACKAGE_PIN M8  IOSTANDARD LVCMOS33 } [get_ports {mat_col[3]}]   ;# LED COL 3
set_property -dict { PACKAGE_PIN M7  IOSTANDARD LVCMOS33 } [get_ports {mat_col[4]}]   ;# LED COL 4
set_property -dict { PACKAGE_PIN N7  IOSTANDARD LVCMOS33 } [get_ports {mat_col[5]}]   ;# LED COL 5

## ---- LCD 2x16 en el puerto de expansión P5 (tabla 12)
##      El LCD se alimenta con 5 V; RW está fijo en '0' (sólo escritura), así el
##      LCD nunca maneja D0..D7 y no llegan 5 V al FPGA.
set_property -dict { PACKAGE_PIN H11 IOSTANDARD LVCMOS33 } [get_ports lcd_rs]      ;# P5-4  RS
set_property -dict { PACKAGE_PIN H12 IOSTANDARD LVCMOS33 } [get_ports lcd_rw]      ;# P5-5  RW
set_property -dict { PACKAGE_PIN G11 IOSTANDARD LVCMOS33 } [get_ports lcd_e]       ;# P5-6  E
set_property -dict { PACKAGE_PIN E13 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[0]}]  ;# P5-7  D0
set_property -dict { PACKAGE_PIN E14 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[1]}]  ;# P5-8  D1
set_property -dict { PACKAGE_PIN E15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[2]}]  ;# P5-9  D2
set_property -dict { PACKAGE_PIN D12 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[3]}]  ;# P5-10 D3
set_property -dict { PACKAGE_PIN D15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[4]}]  ;# P5-11 D4
set_property -dict { PACKAGE_PIN D13 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[5]}]  ;# P5-12 D5
set_property -dict { PACKAGE_PIN C14 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[6]}]  ;# P5-13 D6
set_property -dict { PACKAGE_PIN C15 IOSTANDARD LVCMOS33 } [get_ports {lcd_d[7]}]  ;# P5-14 D7
set_false_path -to [get_ports {lcd_rs lcd_rw lcd_e lcd_d[*]}]

## ---- Puerto serie: canal B del FT2232HL (tabla 1) -> puerto COM en la PC (PuTTY)
##      La tabla nombra las señales desde el FTDI: su TXD entra al FPGA y su RXD sale
##      del FPGA.  Si PuTTY no muestra nada, intercambie R11 y N11.
set_property -dict { PACKAGE_PIN R11 IOSTANDARD LVCMOS33 } [get_ports uart_rx]   ;# FTDI TXD -> FPGA
set_property -dict { PACKAGE_PIN N11 IOSTANDARD LVCMOS33 } [get_ports uart_tx]   ;# FPGA -> FTDI RXD
set_false_path -to [get_ports uart_tx]

## ---- Entradas asíncronas: no se analizan en tiempo (se sincronizan en el diseño)
set_false_path -from [get_ports {joy[*] sw[*] uart_rx}]

## ---- (Opcional) La computadora avanza con 'ce' cada DIV_RAPIDO = 2 ciclos.
##      Si el reporte de tiempos marca rutas fallidas dentro de la computadora,
##      descomente estas dos líneas (válidas sólo con DIV_RAPIDO >= 2):
# set_multicycle_path 2 -setup -from [get_cells -hier -filter {NAME =~ u_comp/*}] -to [get_cells -hier -filter {NAME =~ u_comp/*}]
# set_multicycle_path 1 -hold  -from [get_cells -hier -filter {NAME =~ u_comp/*}] -to [get_cells -hier -filter {NAME =~ u_comp/*}]

## ---- Otros recursos de la tarjeta (no usados por este diseño)
##  FT2232 canal B (no usados): RTS N10  CTS R10  DTR P11
##  FLASH SPI: SDI H14  SDO H15  SCK F5  CS L11
##  DAC MCP48FVB01: SDI A8  SDO A10  SCLK A9  CS A11
