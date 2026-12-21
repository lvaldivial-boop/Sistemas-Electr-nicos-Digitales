; reloj.s : reloj HH:MM:SS con la interrupcion del temporizador T1 de la VIA.
; T1 en modo continuo pide una IRQ cada 50 000 ciclos (5 ms a 10 MHz); la
; rutina de interrupcion cuenta 200 y avanza el reloj en BCD. El programa
; principal solo imprime cuando cambia el segundo. Una tecla regresa.
        .include "monitor.inc"
TICKS   = $10           ; interrupciones en el segundo actual (0 a 199)
SEG     = $11           ; segundos, minutos y horas en BCD
MIN     = $12
HOR     = $13
CAMBIO  = $14           ; la rutina de interrupcion lo pone en 1 cada segundo
VIEJO   = $15           ; vector de IRQ anterior (2 bytes)
PERIODO = 49999         ; N + 1 = 50 000 ciclos en el FPGA (N + 2 en el W65C22)

        .org $0300
reloj:  sei
        lda VEC_IRQ         ; guarda el vector del monitor y pone el propio
        sta VIEJO
        lda VEC_IRQ+1
        sta VIEJO+1
        lda #<isr
        sta VEC_IRQ
        lda #>isr
        sta VEC_IRQ+1
        lda #0
        sta TICKS
        sta SEG
        sta MIN
        sta HOR
        sta CAMBIO
        lda #$40            ; T1 continuo
        sta VIA_ACR
        lda #<PERIODO
        sta VIA_T1CL        ; latch bajo
        lda #>PERIODO
        sta VIA_T1CH        ; latch alto: carga el contador y arranca
        lda #$C0            ; habilita la IRQ de T1
        sta VIA_IER
        ldx #<msg
        ldy #>msg
        jsr PUTS
        jsr mostrar
        cli                 ; a partir de aqui hay interrupciones
lazo:   lda CAMBIO
        beq la2
        lda #0
        sta CAMBIO
        jsr mostrar
la2:    jsr TECLA
        bcc lazo
        sei                 ; termina: quita la IRQ y restaura el vector
        lda #$40
        sta VIA_IER
        lda VIEJO
        sta VEC_IRQ
        lda VIEJO+1
        sta VEC_IRQ+1
        lda #0
        sta VIA_ORB
        jmp CRLF

; mostrar: imprime HH:MM:SS al principio de la linea
mostrar:
        lda #13
        jsr PUTC
        lda HOR
        jsr PRBYTE
        lda #':'
        jsr PUTC
        lda MIN
        jsr PRBYTE
        lda #':'
        jsr PUTC
        lda SEG
        jmp PRBYTE

; isr: rutina de interrupcion. El monitor ya guardo A y X y los restauro antes
; de saltar aqui; la rutina guarda lo que usa y termina con RTI.
isr:    pha
        lda VIA_T1CL        ; leer T1C-L limpia la bandera: si no, la IRQ se repite
        inc TICKS
        lda TICKS
        cmp #200
        bne is9
        lda #0
        sta TICKS
        sed                 ; reloj en BCD (RTI restaura la bandera D)
        clc
        lda SEG
        adc #$01
        sta SEG
        cmp #$60
        bne is8
        lda #0
        sta SEG
        clc
        lda MIN
        adc #$01
        sta MIN
        cmp #$60
        bne is8
        lda #0
        sta MIN
        clc
        lda HOR
        adc #$01
        sta HOR
        cmp #$24
        bne is8
        lda #0
        sta HOR
is8:    cld
        lda SEG             ; segundos en BCD en los LED
        sta VIA_ORB
        lda #1
        sta CAMBIO
is9:    pla
        rti

msg:    .byte "Reloj con IRQ del T1. Una tecla regresa.", 13, 10, 0
