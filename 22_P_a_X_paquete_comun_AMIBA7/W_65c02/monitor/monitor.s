; monitor.s : monitor en ROM para la computadora 6502 del FPGA (practica X).
; Desde la terminal (miniterm a 115200 8N1) permite ver y escribir memoria,
; cargar programas pegando el texto que genera asm65.py --monitor, ejecutarlos
; y ver los registros al regresar o al encontrar un BRK.
; Ensamblar:  python3 asm65.py monitor.s -o monitor.bin --vhdl ../rom65_contenido.vhd --lst monitor.lst
; Solo usa instrucciones del 6502 original.

        .include "monitor.inc"

; --- variables del monitor: pagina cero $F0-$FF ---
PTR     = $F0           ; direccion actual (2 bytes)
FIN     = $F2           ; direccion final (2 bytes)
VAL     = $F4           ; numero leido (2 bytes)
GDIR    = $F6           ; direccion de G (2 bytes)
ULTCR   = $F8           ; <> 0: la linea anterior termino con CR
SPTR    = $FA           ; apuntador de PUTS (2 bytes)
CNT     = $FC
NB      = $FD           ; bytes en la linea del volcado
DIGS    = $FE           ; cifras leidas por GETHEX
FINAL   = $FF           ; <> 0: ultima linea del volcado
; --- variables del monitor: pagina 2 ---
LINEA   = $0200         ; linea de la terminal (terminada en 0)
MAXLIN  = 72
TMP     = $0280
CEROS   = $0281
RA      = $0284         ; registros guardados
RX      = $0285
RY      = $0286
RP      = $0287
RS      = $0288
RPC     = $0289         ; PC del ultimo BRK (2 bytes)
N16     = $0294         ; numero de PRDEC16 (2 bytes)
BUFV    = $02A0         ; bytes de la linea del volcado (16)

        .org $E000
; ===================== arranque en frio (RESET) =====================
inicio: sei
        cld
        ldx #$FF
        txs
        sta ACIA_STATUS     ; reinicio programado de la ACIA
        lda #$0B            ; sin paridad, sin eco, sin IRQ
        sta ACIA_CMD
        lda #$1F            ; 8 bits, 1 de parada
        sta ACIA_CTRL
        lda #$FF
        sta VIA_DDRB        ; puerto B: LED
        lda #$00
        sta VIA_DDRA        ; puerto A: switches
        sta VIA_ORB
        sta RA
        sta RX
        sta RY
        sta RP
        sta RPC
        sta RPC+1
        lda #$FF
        sta RS
        lda #<irq_nada      ; vectores en RAM por omision: RTI
        sta VEC_IRQ
        sta VEC_NMI
        lda #>irq_nada
        sta VEC_IRQ+1
        sta VEC_NMI+1
        lda #$00            ; G sin direccion: $0300
        sta GDIR
        lda #$03
        sta GDIR+1
vacia:  jsr tecla           ; descarta lo que haya en la cola de recepcion
        bcs vacia
        ldx #<titulo
        ldy #>titulo
        jsr puts

; ===================== ciclo de comandos =====================
mon:    ldx #$FF            ; arranque en caliente
        txs
        cld
bucle:  lda ACIA_STATUS     ; si ya llego la siguiente linea (texto pegado)
        and #$08            ; no se imprime el indicador: asi la salida no
        bne bu1             ; es mas larga que la entrada y no se pierden bytes
        lda #'>'
        jsr putc
        lda #' '
        jsr putc
bu1:    jsr leelinea
        ldy #0
        jsr blancos
        lda LINEA,y
        beq bucle
        cmp #'M'
        bne d1
        jmp c_m
d1:     cmp #'G'
        bne d2
        jmp c_g
d2:     cmp #'R'
        bne d3
        jmp c_r
d3:     cmp #'L'            ; (no F: una direccion puede empezar con F)
        bne d4
        jmp c_f
d4:     cmp #'H'
        beq d5
        cmp #'?'
        bne d6
d5:     jmp c_h
d6:     cmp #':'
        bne d7
        iny                 ; ": hh hh ..." sigue donde se quedo
        jmp deposito
d7:     jsr gethex          ; aaaa, aaaa.bbbb o aaaa: hh hh ...
        bne d8
        jmp error
d8:     jsr val_ptr
        jsr blancos
        lda LINEA,y
        bne d9
        jsr ptr15           ; solo aaaa: 16 bytes
        jmp volcado
d9:     cmp #':'
        bne d10
        iny
        jmp deposito
d10:    cmp #'.'
        beq d11
        jmp error
d11:    iny
        jsr blancos
        jsr gethex
        bne d12
        jmp error
d12:    jsr val_fin
        jmp volcado

error:  lda #'?'
        jsr putc
        jsr crlf
        jmp bucle

; --- aaaa: hh hh ...  escribe bytes desde PTR ---
deposito:
        jsr blancos
        lda LINEA,y
        beq dep_fin
        jsr gethex
        beq error
        lda VAL
        ldx #0
        sta (PTR,x)
        inc PTR
        bne deposito
        inc PTR+1
        jmp deposito
dep_fin:
        jmp bucle

; --- M aaaa [bbbb] ---
c_m:    iny
        jsr blancos
        jsr gethex
        beq error
        jsr val_ptr
        jsr blancos
        lda LINEA,y
        bne cm2
        jsr ptr15
        jmp volcado
cm2:    jsr gethex
        beq error
        jsr val_fin
        jmp volcado

; --- volcado de PTR a FIN: 16 bytes por linea con su texto ---
volcado:
        lda FIN             ; si FIN < PTR, solo una linea
        cmp PTR
        lda FIN+1
        sbc PTR+1
        bcs vo1
        jsr ptr15
vo1:    lda #0
        sta FINAL
vlin:   lda PTR+1
        jsr prbyte
        lda PTR
        jsr prbyte
        lda #':'
        jsr putc
        lda #' '
        jsr putc
        lda #0
        sta NB
vbyte:  ldx #0
        lda (PTR,x)
        ldx NB
        sta BUFV,x
        jsr prbyte
        lda #' '
        jsr putc
        inc NB
        lda PTR             ; era el ultimo?
        cmp FIN
        bne vsig
        lda PTR+1
        cmp FIN+1
        bne vsig
        inc FINAL
vsig:   inc PTR
        bne vs2
        inc PTR+1
        bne vs2
        inc FINAL           ; paso de $FFFF a $0000
vs2:    lda FINAL
        bne vasc
        lda NB
        cmp #16
        bne vbyte
vasc:   lda NB              ; rellena si la linea quedo corta
        sta CNT
vrel:   lda CNT
        cmp #16
        beq vas2
        lda #' '
        jsr putc
        jsr putc
        jsr putc
        inc CNT
        jmp vrel
vas2:   lda #'|'
        jsr putc
        ldx #0
vas3:   lda BUFV,x
        cmp #' '
        bcc vpunto
        cmp #$7F
        bcc vimp
vpunto: lda #'.'
vimp:   jsr putc
        inx
        cpx NB
        bne vas3
        lda #'|'
        jsr putc
        jsr crlf
        lda FINAL
        bne vfin
        jsr tecla           ; cualquier tecla detiene el volcado
        bcs vfin
        jmp vlin
vfin:   jmp bucle

; --- L aaaa bbbb hh: llena ---
c_f:    iny
        jsr blancos
        jsr gethex
        beq cf_err
        jsr val_ptr
        jsr blancos
        jsr gethex
        beq cf_err
        jsr val_fin
        jsr blancos
        jsr gethex
        beq cf_err
        lda VAL
        sta TMP
        lda FIN             ; FIN debe ser >= PTR
        cmp PTR
        lda FIN+1
        sbc PTR+1
        bcc cf_err
cf1:    ldx #0
        lda TMP
        sta (PTR,x)
        lda PTR
        cmp FIN
        bne cf2
        lda PTR+1
        cmp FIN+1
        beq cf3
cf2:    inc PTR
        bne cf1
        inc PTR+1
        jmp cf1
cf3:    jmp bucle
cf_err: jmp error

; --- G [aaaa]: ejecuta con JSR; al regresar muestra los registros ---
c_g:    iny
        jsr blancos
        lda LINEA,y
        beq cg1
        jsr gethex
        beq cf_err
        lda VAL
        sta GDIR
        lda VAL+1
        sta GDIR+1
cg1:    ldx #8              ; espera ~1 ms a que llegue el LF que sigue al CR
cg2:    ldy #0              ; (miniterm manda CR LF) y lo descarta, para que
cg3:    dey                 ; el programa no lo tome como una tecla
        bne cg3
        dex
        bne cg2
cg4:    jsr tecla
        bcs cg4
        jsr salto
        php                 ; regreso del programa con RTS
        sta RA
        stx RX
        sty RY
        pla
        sta RP
        tsx
        stx RS
        cld
        jsr crlf
        jsr mregs
        jmp mon
salto:  jmp (GDIR)

; --- R ---
c_r:    jsr mregs
        jmp bucle

; --- H ---
c_h:    ldx #<ayuda
        ldy #>ayuda
        jsr puts
        jmp bucle

; ===================== subrutinas internas =====================
; leelinea: lee una linea con eco en LINEA (mayusculas, termina en 0).
; Retroceso (BS o DEL) borra; otros controles se ignoran. La linea termina
; con CR (teclado, o texto pegado con CR LF) o con LF solo (archivo enviado
; tal cual); el LF que sigue a un CR se descarta.
leelinea:
        ldy #0
ll1:    jsr getc
        cmp #13
        beq llcr
        cmp #10
        beq lllf
        cmp #8
        beq llbs
        cmp #$7F
        beq llbs
        cmp #' '
        bcc ll1
        cpy #MAXLIN
        bcs ll1
        cmp #'a'
        bcc ll2
        cmp #'z'+1
        bcs ll2
        and #$DF
ll2:    ldx #0
        stx ULTCR
        sta LINEA,y
        jsr putc
        iny
        jmp ll1
llbs:   cpy #0
        beq ll1
        dey
        lda #8
        jsr putc
        lda #' '
        jsr putc
        lda #8
        jsr putc
        jmp ll1
lllf:   lda ULTCR           ; LF despues de CR: se ignora
        beq lf1
        lda #0
        sta ULTCR
        jmp ll1
lf1:    lda #0              ; LF solo termina la linea; se contesta solo LF
        sta LINEA,y         ; para que la salida no sea mas larga que la
        lda #10             ; entrada (miniterm lo muestra como salto completo)
        jmp putc
llcr:   lda #1
        sta ULTCR
        lda #0
        sta LINEA,y
        jmp crlf

; blancos: salta espacios en LINEA desde Y
blancos:
        lda LINEA,y
        cmp #' '
        bne bl1
        iny
        bne blancos
bl1:    rts

; gethex: lee cifras hexadecimales de LINEA desde Y y deja el numero en VAL.
; Regresa con Z = 1 si no habia ninguna cifra.
gethex: lda #0
        sta VAL
        sta VAL+1
        sta DIGS
gh1:    lda LINEA,y
        jsr eshex
        bcs gh3
        ldx #4
gh2:    asl VAL
        rol VAL+1
        dex
        bne gh2
        ora VAL
        sta VAL
        inc DIGS
        iny
        jmp gh1
gh3:    lda DIGS
        rts

; eshex: si A es '0'-'9' o 'A'-'F' deja su valor en A y C = 0; si no, C = 1
eshex:  cmp #'0'
        bcc ehno
        cmp #'9'+1
        bcc ehdig
        cmp #'A'
        bcc ehno
        cmp #'F'+1
        bcs ehno
        sbc #$36            ; C = 0: resta $37 ('A' -> 10)
        clc
        rts
ehdig:  sbc #$2F            ; C = 0: resta $30
        clc
        rts
ehno:   sec
        rts

val_ptr:
        lda VAL
        sta PTR
        lda VAL+1
        sta PTR+1
        rts
val_fin:
        lda VAL
        sta FIN
        lda VAL+1
        sta FIN+1
        rts
; ptr15: FIN = PTR + 15 (sin pasar de $FFFF)
ptr15:  clc
        lda PTR
        adc #15
        sta FIN
        lda PTR+1
        adc #0
        sta FIN+1
        bcc p15
        lda #$FF
        sta FIN
        sta FIN+1
p15:    rts

; mregs: A=.. X=.. Y=.. S=.. P=..  NV-BDIZC=........
mregs:  ldx #<t_a
        ldy #>t_a
        jsr puts
        lda RA
        jsr prbyte
        ldx #<t_x
        ldy #>t_x
        jsr puts
        lda RX
        jsr prbyte
        ldx #<t_y
        ldy #>t_y
        jsr puts
        lda RY
        jsr prbyte
        ldx #<t_s
        ldy #>t_s
        jsr puts
        lda RS
        jsr prbyte
        ldx #<t_p
        ldy #>t_p
        jsr puts
        lda RP
        jsr prbyte
        ldx #<t_nv
        ldy #>t_nv
        jsr puts
        lda RP
        sta TMP
        ldx #8
mr1:    asl TMP
        lda #'0'
        adc #0              ; '0' + bit que salio en C
        jsr putc
        dex
        bne mr1
        jmp crlf

; ===================== rutinas publicas (tabla en $FF00) =====================
putc:   pha
pc1:    lda ACIA_STATUS     ; espera lugar en la cola de transmision (TDRE)
        and #$10
        beq pc1
        pla
        sta ACIA_DATA
        rts

getc:   lda ACIA_STATUS     ; espera un byte recibido (RDRF)
        and #$08
        beq getc
        lda ACIA_DATA
        rts

tecla:  lda ACIA_STATUS
        and #$08
        beq tc1
        lda ACIA_DATA
        sec
        rts
tc1:    clc
        rts

crlf:   pha
        lda #13
        jsr putc
        lda #10
        jsr putc
        pla
        rts

prbyte: php
        cld
        pha
        lsr A
        lsr A
        lsr A
        lsr A
        jsr prnib
        pla
        pha
        jsr prnib
        pla
        plp
        rts
prnib:  and #$0F
        ora #'0'
        cmp #'9'+1
        bcc pn1
        adc #6              ; C = 1: suma 7 ('9'+1 -> 'A')
pn1:    jmp putc

puts:   stx SPTR
        sty SPTR+1
        ldy #0
ps1:    lda (SPTR),y
        beq ps2
        jsr putc
        iny
        bne ps1
        inc SPTR+1
        jmp ps1
ps2:    rts

; prdec: A en decimal (0 a 255). Conserva X y Y
prdec:  sta N16
        txa
        pha
        tya
        pha
        lda #0
        sta N16+1
        ldx N16
        ldy #0
        jsr prdec16
        pla
        tay
        pla
        tax
        rts

; prdec16: X (bajo), Y (alto) en decimal (0 a 65535), sin ceros a la izquierda
prdec16:
        php
        cld
        stx N16
        sty N16+1
        lda #0
        sta CEROS
        ldx #0
pd1:    ldy #0              ; Y = cifra (restas sucesivas)
pd2:    lda N16
        cmp POTL,x
        lda N16+1
        sbc POTH,x
        bcc pd3
        lda N16
        sec
        sbc POTL,x
        sta N16
        lda N16+1
        sbc POTH,x
        sta N16+1
        iny
        jmp pd2
pd3:    tya
        bne pd4
        lda CEROS
        beq pd5
pd4:    tya
        ora #'0'
        jsr putc
        lda #1
        sta CEROS
pd5:    inx
        cpx #4
        bne pd1
        lda N16             ; unidades: siempre se imprimen
        ora #'0'
        jsr putc
        plp
        rts
POTL:   .byte <10000, <1000, <100, <10
POTH:   .byte >10000, >1000, >100, >10

; ===================== interrupciones =====================
; IRQ y BRK comparten vector. BRK: guarda los registros, los muestra y
; regresa al monitor. IRQ de hardware: salta a la rutina de VEC_IRQ.
irq:    pha
        txa
        pha
        tsx
        lda $0103,x         ; P guardado: bit 4 (B) = 1 si fue BRK
        and #$10
        bne esbrk
        pla
        tax
        pla
        jmp (VEC_IRQ)
esbrk:  pla
        sta RX
        pla
        sta RA
        sty RY
        pla
        sta RP
        pla                 ; PC guardado = direccion del BRK + 2
        sec
        sbc #2
        sta RPC
        pla
        sbc #0
        sta RPC+1
        tsx
        stx RS
        cld
        ldx #<t_brk
        ldy #>t_brk
        jsr puts
        lda RPC+1
        jsr prbyte
        lda RPC
        jsr prbyte
        jsr crlf
        jsr mregs
        jmp mon
nmi:    jmp (VEC_NMI)
irq_nada:
        rti

; ===================== textos =====================
titulo: .byte 13, 10, "MONITOR 6502 UACM v1.0   H = ayuda", 13, 10, 0
t_a:    .byte "A=", 0
t_x:    .byte " X=", 0
t_y:    .byte " Y=", 0
t_s:    .byte " S=", 0
t_p:    .byte " P=", 0
t_nv:   .byte "  NV-BDIZC=", 0
t_brk:  .byte 13, 10, "BRK en ", 0
ayuda:  .byte "Comandos (numeros en hexadecimal):", 13, 10
        .byte "  aaaa             muestra 16 bytes desde aaaa", 13, 10
        .byte "  aaaa.bbbb        muestra de aaaa a bbbb (una tecla lo detiene)", 13, 10
        .byte "  M aaaa [bbbb]    lo mismo", 13, 10
        .byte "  aaaa: hh hh ...  escribe bytes desde aaaa", 13, 10
        .byte "  : hh hh ...      sigue en la direccion que sigue a la ultima usada", 13, 10
        .byte "  L aaaa bbbb hh   llena de aaaa a bbbb con hh", 13, 10
        .byte "  G [aaaa]         ejecuta en aaaa (0300) con JSR. RTS regresa", 13, 10
        .byte "  R                muestra los registros", 13, 10
        .byte "Programas en 0300-3FFF. Rutinas en FF00 (monitor.inc).", 13, 10, 0

; ===================== tabla de saltos (no mover) =====================
        .org $FF00
        jmp putc            ; FF00 PUTC
        jmp getc            ; FF03 GETC
        jmp tecla           ; FF06 TECLA
        jmp prbyte          ; FF09 PRBYTE
        jmp crlf            ; FF0C CRLF
        jmp puts            ; FF0F PUTS
        jmp prdec           ; FF12 PRDEC
        jmp prdec16         ; FF15 PRDEC16
        jmp mon             ; FF18 MONITOR

        .org $FFFA
        .word nmi, inicio, irq
