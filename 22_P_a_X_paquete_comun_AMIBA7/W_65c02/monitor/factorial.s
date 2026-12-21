; factorial.s : n! para n = 0 a 8 con una subrutina recursiva.
; Muestra como crece la pila: cada nivel guarda n (PHA) y la direccion de
; regreso (JSR), 3 bytes por nivel.
        .include "monitor.inc"
N       = $10
RES     = $12           ; resultado (2 bytes)
MC      = $14           ; multiplicando de MUL16 (2 bytes)
MUL     = $16
MINS    = $17           ; valor mas bajo del apuntador de pila

        .org $0300
inicio: lda #0
        sta N
lazo:   tsx
        stx MINS
        lda N
        jsr PRDEC
        ldx #<t_fact
        ldy #>t_fact
        jsr PUTS
        lda N
        jsr fact
        ldx RES
        ldy RES+1
        jsr PRDEC16
        ldx #<t_pila
        ldy #>t_pila
        jsr PUTS
        lda MINS
        jsr PRBYTE
        jsr CRLF
        inc N
        lda N
        cmp #9
        bne lazo
        rts

; fact: RES = A! (A de 0 a 8). Recursiva: n! = n x (n-1)!
fact:   tsx                 ; registra la pila mas profunda
        cpx MINS
        bcs f0
        stx MINS
f0:     cmp #2
        bcs f1
        lda #1              ; 0! = 1! = 1
        sta RES
        lda #0
        sta RES+1
        rts
f1:     pha                 ; guarda n en la pila
        sec
        sbc #1
        jsr fact            ; RES = (n-1)!
        pla                 ; recupera n
        jsr mul16           ; RES = RES x n
        rts

; mul16: RES = RES x A (16 x 8 bits, resultado de 16 bits)
mul16:  sta MUL
        lda RES
        sta MC
        lda RES+1
        sta MC+1
        lda #0
        sta RES
        sta RES+1
        ldx #8
mm1:    lsr MUL
        bcc mm2
        clc
        lda RES
        adc MC
        sta RES
        lda RES+1
        adc MC+1
        sta RES+1
mm2:    asl MC
        rol MC+1
        dex
        bne mm1
        rts

t_fact: .byte "! = ", 0
t_pila: .byte "      S minimo = $", 0
