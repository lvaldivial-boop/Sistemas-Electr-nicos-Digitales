; bcd.s : contador decimal 00 a 99 con aritmetica BCD (SED / CLD).
; Muestra la cuenta en los LED (dos cifras decimales, una por nibble) y en la
; terminal. Una tecla regresa al monitor.
        .include "monitor.inc"
CUENTA  = $10
VECES   = $11

        .org $0300
bcd:    ldx #<msg
        ldy #>msg
        jsr PUTS
        lda #$00
        sta CUENTA
lazo:   lda CUENTA
        sta VIA_ORB
        jsr PRBYTE          ; en BCD, el hexadecimal se lee como decimal
        lda #13             ; regresa al principio de la linea
        jsr PUTC
        lda #8              ; retardo: 8 x 327 680 ciclos = 0.26 s a 10 MHz
        sta VECES
r0:     ldy #0
r1:     ldx #0
r2:     dex
        bne r2
        dey
        bne r1
        dec VECES
        bne r0
        jsr TECLA
        bcs fin
        sed                 ; suma en decimal
        clc
        lda CUENTA
        adc #$01            ; 09 + 1 = 10 ; 99 + 1 = 00 con C = 1
        sta CUENTA
        cld
        jmp lazo
fin:    jsr CRLF
        lda #0
        sta VIA_ORB
        rts

msg:    .byte "Contador BCD 00-99. Una tecla regresa.", 13, 10, 0
