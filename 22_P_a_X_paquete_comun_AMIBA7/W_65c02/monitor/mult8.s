; mult8.s : multiplicacion de 8 x 8 bits por corrimiento y suma.
; Los operandos se escriben con el monitor en $20 y $21, por ejemplo
;     0020: 0C 0D        (12 x 13)
; y luego G 0300. Imprime "12 x 13 = 156 ($009C)".
        .include "monitor.inc"
MCANDO  = $20           ; multiplicando
MCADOR  = $21           ; multiplicador
PROD    = $22           ; producto (2 bytes)
MC16    = $24           ; multiplicando extendido a 16 bits (2 bytes)
BITS    = $26           ; copia del multiplicador que se va corriendo

        .org $0300
mult8:  lda #0
        sta PROD
        sta PROD+1
        sta MC16+1
        lda MCANDO
        sta MC16
        lda MCADOR
        sta BITS
        ldx #8              ; 8 bits del multiplicador
m1:     lsr BITS            ; bit menos significativo -> C
        bcc m2
        clc                 ; si el bit es 1: PROD = PROD + MC16
        lda PROD
        adc MC16
        sta PROD
        lda PROD+1
        adc MC16+1
        sta PROD+1
m2:     asl MC16            ; MC16 = MC16 x 2
        rol MC16+1
        dex
        bne m1
        lda MCANDO          ; imprime el resultado
        jsr PRDEC
        ldx #<t_por
        ldy #>t_por
        jsr PUTS
        lda MCADOR
        jsr PRDEC
        ldx #<t_igual
        ldy #>t_igual
        jsr PUTS
        ldx PROD
        ldy PROD+1
        jsr PRDEC16
        ldx #<t_hex
        ldy #>t_hex
        jsr PUTS
        lda PROD+1
        jsr PRBYTE
        lda PROD
        jsr PRBYTE
        lda #')'
        jsr PUTC
        jmp CRLF            ; CRLF termina con RTS: regresa al monitor

t_por:   .byte " x ", 0
t_igual: .byte " = ", 0
t_hex:   .byte " ($", 0
