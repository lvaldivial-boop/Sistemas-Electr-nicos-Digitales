; hola.s : saludo por la ACIA, eco de lo que se escribe en la terminal y
; cuenta de teclas en los LED del puerto B de la VIA.
; Solo usa instrucciones del 6502 original: corre igual en un 65C02, en un
; 65C816 en modo emulacion y en el nucleo 6502 del FPGA.
        .org ORIGEN
inicio: sei
        cld
        ldx #$FF
        txs
        sta ACIA_STATUS     ; reinicio programado de la ACIA
        lda #$0B            ; sin paridad, sin eco, sin IRQ, DTR activo
        sta ACIA_CMD
        lda #$1F            ; 8 bits, 1 de parada, reloj interno, 19200 baudios
        sta ACIA_CTRL
        lda #$FF
        sta VIA_DDRB        ; puerto B: salidas (LED)
        lda #$00
        sta VIA_DDRA        ; puerto A: entradas (switches)
        sta CUENTA
        sta VIA_ORB
        ldx #0
saludo: lda mensaje,x
        beq eco
        jsr putc
        inx
        bne saludo

eco:    jsr getc            ; espera una tecla
        jsr putc            ; la devuelve (eco)
        tay
        inc CUENTA          ; cuenta las teclas en los LED
        lda CUENTA
        sta VIA_ORB
        tya
        cmp #13             ; con Enter agrega un salto de linea
        bne eco
        lda #10
        jsr putc
        jmp eco

; getc: espera a que la ACIA reciba un byte (bit 3 de estado) y lo deja en A
getc:   lda ACIA_STATUS
        and #$08
        beq getc
        lda ACIA_DATA
        rts

; putc: envia A por la ACIA. No consulta el bit TDRE porque en el W65C51N
; no es confiable: espera un tiempo fijo. Conserva A, X y Y.
putc:   pha
        sta ACIA_DATA
        txa
        pha
        tya
        pha
        ldx #RETARDO
ret1:   ldy #0
ret2:   dey
        bne ret2
        dex
        bne ret1
        pla
        tay
        pla
        tax
        pla
        rts

mensaje: .byte "HOLA UACM - 6502", 13, 10, 0
