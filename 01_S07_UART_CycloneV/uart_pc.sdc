# uart_pc.sdc : restriccion de reloj de 50 MHz (periodo 20 ns)
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
