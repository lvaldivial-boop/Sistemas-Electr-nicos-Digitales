create_clock -name clock_50 -period 20.000 [get_ports {clock_50}]
# El reloj del SAP-1 (clk_sap, 2 Hz / 1 kHz) sale de un registro y maneja los
# chips 74xx como en el libro; Quartus mostrara avisos de reloj derivado.
# A estas frecuencias no hay problema de tiempos.
derive_clock_uncertainty
set_false_path -from [get_ports {sw[*] pb[*] rxd}]
set_false_path -to   [get_ports {ledr[*] ledg[*] hex0[*] hex1[*] hex2[*] hex3[*] txd lcd_*}]
