; hola_usb.s : APENDICE W, ruta A. Saludo y eco por el MISMO USB de la W65C816SXB
; (el conector micro USB que alimenta la tarjeta), sin adaptador en la ACIA.
; El USB de la SXB es un FT245R conectado a la VIA del sistema ($7FE0):
;   puerto A = datos D0..D7
;   PB0 = TXE# (1 = no hay lugar para transmitir)   PB1 = RXF# (0 = llego un byte)
;   PB2 = WR (escribe en el flanco de bajada)       PB3 = RD# (activo en bajo)
; (WDCMON User Manual v2.0, seccion "W65C02SXB/W65C816SXB Using U5 W65C22 with FT245R")
; Se carga con sxb_carga.py en $2000. Despues se abre PuTTY en ese mismo COM
; y se presiona una tecla: aparece el saludo y luego el eco.

ORIGEN   = $2000
USB_ORB  = $7FE0        ; VIA del sistema (USB)
USB_ORA  = $7FE1
USB_DDRB = $7FE2
USB_DDRA = $7FE3
VIA_ORB  = $7FC0        ; VIA de usuario: LED en J3
VIA_DDRB = $7FC2
CUENTA   = $0200

        .org ORIGEN
inicio: sei
        cld
        ldx #$FF
        txs
        lda #$08            ; RD# = 1, WR = 0
        sta USB_ORB
        lda #$0C            ; PB2 y PB3 salidas; PB0, PB1 entradas
        sta USB_DDRB
        lda #$00
        sta USB_DDRA        ; datos como entradas mientras no se escribe
        lda #$FF
        sta VIA_DDRB        ; LED
        lda #$00
        sta CUENTA
        sta VIA_ORB
        jsr getc            ; espera la primera tecla (PuTTY ya abierto)
        ldx #0
saludo: lda mensaje,x
        beq eco
        jsr putc
        inx
        bne saludo

eco:    jsr getc
        jsr putc
        tay
        inc CUENTA
        lda CUENTA
        sta VIA_ORB
        tya
        cmp #13
        bne eco
        lda #10
        jsr putc
        jmp eco

getc:   lda USB_ORB
        and #$02            ; RXF# = 0 cuando hay un byte
        bne getc
        lda #$00            ; RD# = 0
        sta USB_ORB
        nop
        nop
        lda USB_ORA         ; dato
        pha
        lda #$08            ; RD# = 1
        sta USB_ORB
        pla
        rts

putc:   pha
pc1:    lda USB_ORB
        and #$01            ; TXE# = 1: el FIFO esta lleno, esperar
        bne pc1
        pla
        pha
        sta USB_ORA
        lda #$FF
        sta USB_DDRA        ; el puerto A maneja el bus de datos
        lda #$0C            ; WR = 1 (RD# sigue en 1)
        sta USB_ORB
        lda #$08            ; WR = 0: el FT245R toma el dato
        sta USB_ORB
        lda #$00
        sta USB_DDRA        ; suelta el bus
        pla
        rts

mensaje: .byte "HOLA UACM - 6502 por USB", 13, 10, 0
