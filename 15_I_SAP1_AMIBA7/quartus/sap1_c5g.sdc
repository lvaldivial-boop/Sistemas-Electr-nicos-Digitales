create_clock -name clock_50 -period 20.000 [get_ports {clock_50}]
derive_clock_uncertainty
set_false_path -from [get_ports {sw[*] pb[*] rxd}]
set_false_path -to   [get_ports {ledr[*] ledg[*] hex0[*] hex1[*] hex2[*] hex3[*] txd lcd_*}]
