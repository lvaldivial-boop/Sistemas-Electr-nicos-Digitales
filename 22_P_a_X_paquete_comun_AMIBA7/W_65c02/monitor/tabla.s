; tabla.s : tabla de multiplicar del numero de los switches (0 a 255),
; calculada con sumas de 16 bits (ADC con acarreo) e impresa en decimal.
; Ensamblar:  python3 ../../herramientas/asm65.py tabla.s --monitor tabla.txt --lst tabla.lst
        .include "monitor.inc"
N       = $10
ACU     = $12           ; producto parcial (2 bytes)
I       = $14

        .org $0300
tabla:  lda VIA_ORA
        sta N
        lda #0
        sta ACU
        sta ACU+1
        lda #1
        sta I
lazo:   clc                 ; ACU = ACU + N (16 bits)
        lda ACU
        adc N
        sta ACU
        lda ACU+1
        adc #0
        sta ACU+1
        lda N
        jsr PRDEC
        ldx #<por
        ldy #>por
        jsr PUTS
        lda I
        jsr PRDEC
        ldx #<igual
        ldy #>igual
        jsr PUTS
        ldx ACU
        ldy ACU+1
        jsr PRDEC16
        jsr CRLF
        inc I
        lda I
        cmp #11
        bne lazo
        rts

por:    .byte " x ", 0
igual:  .byte " = ", 0
