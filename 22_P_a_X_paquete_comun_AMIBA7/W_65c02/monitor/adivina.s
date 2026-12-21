; adivina.s : juego "adivina el numero" (1 a 100). Ejemplo de proyecto final:
; usa la terminal, lectura de numeros en decimal, comparaciones y los LED.
        .include "monitor.inc"
SEMILLA = $10           ; contador que corre mientras se espera la tecla (2 bytes)
SECRETO = $12
NUM     = $13
INTENTOS = $14
DOBLE   = $15
CIFRA   = $16

        .org $0300
adivina:
        ldx #<t_ini
        ldy #>t_ini
        jsr PUTS
esp:    inc SEMILLA         ; el tiempo que tarda la persona es el azar
        bne es2
        inc SEMILLA+1
es2:    jsr TECLA
        bcc esp
        lda SEMILLA         ; SECRETO = SEMILLA mod 100 + 1
md1:    cmp #100
        bcc md2
        sbc #100
        jmp md1
md2:    clc
        adc #1
        sta SECRETO
        lda #0
        sta INTENTOS
        ldx #<t_listo
        ldy #>t_listo
        jsr PUTS
turno:  inc INTENTOS
        lda INTENTOS
        sta VIA_ORB         ; intentos en los LED
        ldx #<t_num
        ldy #>t_num
        jsr PUTS
        jsr leenum
        cmp SECRETO
        beq gana
        bcc menor
        ldx #<t_chico       ; NUM > SECRETO
        ldy #>t_chico
        jsr PUTS
        jmp turno
menor:  ldx #<t_grande
        ldy #>t_grande
        jsr PUTS
        jmp turno
gana:   ldx #<t_gana
        ldy #>t_gana
        jsr PUTS
        lda INTENTOS
        jsr PRDEC
        ldx #<t_int
        ldy #>t_int
        jsr PUTS
        rts

; leenum: lee un numero decimal (0 a 255) hasta Enter; lo deja en A
leenum: lda #0
        sta NUM
ln1:    jsr GETC
        cmp #13
        beq ln9
        cmp #'0'
        bcc ln1
        cmp #'9'+1
        bcs ln1
        jsr PUTC
        and #$0F
        sta CIFRA
        lda NUM             ; NUM = NUM x 10 + CIFRA = NUM x 8 + NUM x 2 + CIFRA
        asl A
        sta DOBLE
        asl A
        asl A
        clc
        adc DOBLE
        clc
        adc CIFRA
        sta NUM
        jmp ln1
ln9:    jsr CRLF
        lda NUM
        rts

t_ini:    .byte "ADIVINA EL NUMERO (1 a 100). Presiona una tecla para empezar.", 13, 10, 0
t_listo:  .byte "Ya pense un numero.", 13, 10, 0
t_num:    .byte "Tu numero: ", 0
t_chico:  .byte "  Es mas chico.", 13, 10, 0
t_grande: .byte "  Es mas grande.", 13, 10, 0
t_gana:   .byte "  Correcto! Lo lograste en ", 0
t_int:    .byte " intentos.", 13, 10, 0
