# audio_tone.sdc : reloj de 50 MHz; BCLK y LRCK entran asincronos (se sincronizan)
create_clock -name CLOCK_50 -period 20.000 [get_ports {CLOCK_50}]
derive_clock_uncertainty
set_false_path -from [get_ports {AUD_BCLK AUD_DACLRCK}]
