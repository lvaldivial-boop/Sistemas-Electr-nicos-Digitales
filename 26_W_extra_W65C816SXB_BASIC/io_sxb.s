; io_sxb.s : entrada y salida por el micro USB de la W65C816SXB.
; El FT245R esta conectado a la VIA del sistema ($7FE0):
;   puerto A = datos, PB0 = TXE# (1 = sin lugar), PB1 = RXF# (0 = hay dato),
;   PB2 = WR (escribe en el flanco de bajada), PB3 = RD# (activo en bajo).
; (WDCMON User Manual v2.0)
USB_ORB  = $7FE0
USB_ORA  = $7FE1
USB_DDRB = $7FE2
USB_DDRA = $7FE3

IOINIT: lda #$08            ; RD# = 1, WR = 0
        sta USB_ORB
        lda #$0C            ; PB2, PB3 salidas
        sta USB_DDRB
        lda #0
        sta USB_DDRA
        rts

; envia A (conserva A, X, Y)
OUTRAW: pha
OR1:    lda USB_ORB
        and #$01
        bne OR1
        pla
        pha
        sta USB_ORA
        lda #$FF
        sta USB_DDRA
        lda #$0C            ; WR = 1
        sta USB_ORB
        lda #$08            ; WR = 0: el FT245R toma el dato
        sta USB_ORB
        lda #0
        sta USB_DDRA
        pla
        rts

; espera un byte y lo regresa en A (conserva X, Y)
INRAW:  lda USB_ORB
        and #$02
        bne INRAW
RDBYTE: lda #$00            ; RD# = 0
        sta USB_ORB
        nop
        nop
        lda USB_ORA
        pha
        lda #$08            ; RD# = 1
        sta USB_ORB
        pla
        rts

; C = 1 y A = byte si llego uno; C = 0 si no
POLLRAW: lda USB_ORB
        and #$02
        beq PO1
        clc
        rts
PO1:    jsr RDBYTE
        sec
        rts
