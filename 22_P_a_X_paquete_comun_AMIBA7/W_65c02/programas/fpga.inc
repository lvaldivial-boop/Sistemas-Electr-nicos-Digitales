; fpga.inc : mapa de memoria de la computadora 6502 en el FPGA (sbc65).
; Las direcciones de E/S son las mismas de la W65C816SXB, asi el mismo
; programa corre en las dos; solo cambian ORIGEN y RETARDO.
ORIGEN      = $E000     ; ROM de 8 KB: $E000-$FFFF
ACIA_DATA   = $7F80     ; ACIA compatible con 65C51
ACIA_STATUS = $7F81
ACIA_CMD    = $7F82
ACIA_CTRL   = $7F83
VIA_ORB     = $7FC0     ; VIA compatible con 65C22 (solo puertos A y B)
VIA_ORA     = $7FC1
VIA_DDRB    = $7FC2
VIA_DDRA    = $7FC3
RETARDO     = 1         ; vueltas de 256 del retardo despues de cada caracter
CUENTA      = $0200     ; variable en RAM
