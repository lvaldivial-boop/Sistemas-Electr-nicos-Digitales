## param_elec.xdc : AMIBA 7 Rev B, puerto P1
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]
set_property -dict {PACKAGE_PIN M9  IOSTANDARD LVCMOS33} [get_ports clk50]
create_clock -period 20.000 [get_ports clk50]
set_property -dict {PACKAGE_PIN B13 IOSTANDARD LVCMOS33} [get_ports sw1]
## P1 pin 4 (GPIO0), pin 5 (GPIO1) y pin 6 (GPIO2)
set_property -dict {PACKAGE_PIN R5 IOSTANDARD LVCMOS33 DRIVE 12} [get_ports {gpio[0]}]
set_property -dict {PACKAGE_PIN N2 IOSTANDARD LVCMOS33 DRIVE 4}  [get_ports {gpio[1]}]
set_property -dict {PACKAGE_PIN N4 IOSTANDARD LVCMOS33 DRIVE 12} [get_ports {gpio[2]}]
