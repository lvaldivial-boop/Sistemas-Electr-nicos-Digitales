; luces.s : luz que se desplaza en los LED. Los switches dan la velocidad
; (SW = 0: la mas rapida, unos 33 ms por paso a 10 MHz). Una tecla en la
; terminal regresa al monitor.
; Ensamblar:  python3 ../../herramientas/asm65.py luces.s --monitor luces.txt --lst luces.lst
        .include "monitor.inc"
PATRON  = $10
VECES   = $11

        .org $0300
luces:  ldx #<msg
        ldy #>msg
        jsr PUTS
        lda #$01
        sta PATRON
ciclo:  lda PATRON
        sta VIA_ORB
        lda VIA_ORA         ; retardo de (SW + 1) x 327 680 ciclos
        sta VECES
        inc VECES           ; SW = $FF da 0, que equivale a 256 vueltas
r0:     ldy #0
r1:     ldx #0
r2:     dex                 ; 2 ciclos
        bne r2              ; 3 ciclos: 256 x 5 = 1280 ciclos
        dey
        bne r1              ; 256 x 1280 = 327 680 ciclos (32.8 ms)
        dec VECES
        bne r0
        jsr TECLA           ; hay tecla?
        bcs fin
        asl PATRON          ; siguiente LED
        bne ciclo
        lda #$01            ; despues del LED 8 vuelve al 1
        sta PATRON
        jmp ciclo
fin:    lda #0
        sta VIA_ORB
        rts

msg:    .byte "LUCES: los switches dan la velocidad. Una tecla regresa.", 13, 10, 0
