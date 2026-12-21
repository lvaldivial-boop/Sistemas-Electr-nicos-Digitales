; texto.s : modos de direccionamiento con cadenas y tablas.
; Lee una frase (absoluto indexado con Y), la escribe al reves y en
; mayusculas, cuenta las vocales con una tabla (absoluto indexado con X) e
; imprime los mensajes con una tabla de apuntadores (indirecto indexado).
        .include "monitor.inc"
BUF     = $0800         ; frase (hasta 60 caracteres)
LARGO   = $10
PTR     = $12           ; apuntador para (PTR),Y (2 bytes)
NVOC    = $14

        .org $0300
texto:  ldx #0
        jsr msg             ; "Escribe una frase y Enter: "
        jsr leer
        ldx #1
        jsr msg             ; "Al reves:    "
        ldy LARGO
rv1:    cpy #0
        beq rv2
        dey
        lda BUF,y
        jsr PUTC
        jmp rv1
rv2:    jsr CRLF
        ldx #2
        jsr msg             ; "Mayusculas:  "
        ldy #0
my1:    cpy LARGO
        beq my3
        lda BUF,y
        cmp #'a'
        bcc my2
        cmp #'z'+1
        bcs my2
        and #$DF            ; quita el bit 5: minuscula -> mayuscula
my2:    jsr PUTC
        iny
        jmp my1
my3:    jsr CRLF
        lda #0
        sta NVOC
        ldy #0
vo1:    cpy LARGO
        beq vo4
        lda BUF,y
        ora #$20            ; pone el bit 5: mayuscula -> minuscula
        ldx #4
vo2:    cmp VOCALES,x       ; busca en la tabla
        beq vo3
        dex
        bpl vo2
        jmp vo5
vo3:    inc NVOC
vo5:    iny
        jmp vo1
vo4:    ldx #3
        jsr msg             ; "Vocales:      "
        lda NVOC
        jsr PRDEC
        jmp CRLF

; msg: imprime el mensaje numero X con la tabla de apuntadores MSGL/MSGH
msg:    lda MSGL,x
        sta PTR
        lda MSGH,x
        sta PTR+1
        ldy #0
ms1:    lda (PTR),y         ; indirecto indexado
        beq ms2
        jsr PUTC
        iny
        bne ms1
ms2:    rts

; leer: lee una linea en BUF con eco; LARGO = numero de caracteres
leer:   ldy #0
le1:    jsr GETC
        cmp #13
        beq le3
        cmp #8
        beq le4
        cmp #$7F
        beq le4
        cmp #' '
        bcc le1             ; ignora LF y otros controles
        cpy #60
        bcs le1
        sta BUF,y
        jsr PUTC
        iny
        jmp le1
le4:    cpy #0
        beq le1
        dey
        lda #8
        jsr PUTC
        lda #' '
        jsr PUTC
        lda #8
        jsr PUTC
        jmp le1
le3:    sty LARGO
        jmp CRLF

VOCALES: .byte "aeiou"
MSGL:   .byte <s0, <s1, <s2, <s3
MSGH:   .byte >s0, >s1, >s2, >s3
s0:     .byte "Escribe una frase y Enter: ", 0
s1:     .byte "Al reves:    ", 0
s2:     .byte "Mayusculas:  ", 0
s3:     .byte "Vocales:     ", 0
