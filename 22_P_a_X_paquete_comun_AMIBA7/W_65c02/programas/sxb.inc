; sxb.inc : mapa de memoria de la W65C816SXB (modo emulacion, 8 MHz).
; ACIA, PIA y VIA de usuario segun la cabecera w65c816sxb.h de A. Jacobs:
; ACIA $7F80, PIA $7FA0, VIA de usuario $7FC0, VIA del sistema $7FE0.
; El programa se carga en RAM con el monitor de WDC; revisa en su
; documentacion que la zona desde ORIGEN este libre.
ORIGEN      = $2000
ACIA_DATA   = $7F80
ACIA_STATUS = $7F81
ACIA_CMD    = $7F82
ACIA_CTRL   = $7F83
VIA_ORB     = $7FC0     ; VIA de usuario: puerto B en el conector J3
VIA_ORA     = $7FC1
VIA_DDRB    = $7FC2
VIA_DDRA    = $7FC3
RETARDO     = 4         ; a 8 MHz y 19200 baudios un caracter tarda 4160 ciclos
CUENTA      = $0200
