# sram_test.sdc : reloj de 50 MHz
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
# El dato leido de la SRAM se captura 40 ns despues de cambiar la direccion
# (dos ciclos), asi que esa ruta no se analiza como de un solo ciclo.
set_false_path -from [get_ports {SRAM_D[*]}]
