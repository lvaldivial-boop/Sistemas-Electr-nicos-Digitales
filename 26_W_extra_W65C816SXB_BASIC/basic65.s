; ==========================================================================
;  basic65.s : interprete BASIC para 6502 (W65C816SXB en modo emulacion)
;  Misma idea que el BASIC de la computadora HC11 del apendice H:
;  numeros enteros de 32 bits en CENTESIMAS (2 decimales).
;
;  Comandos:      RUN  LIST  NEW  BYE        nnn texto (agrega o cambia la linea)
;                                            nnn       (borra la linea)
;  Instrucciones: PRINT (o ?)  INPUT  LET  IF..THEN  GOTO  GOSUB  RETURN
;                 FOR..TO..STEP  NEXT  END  STOP  REM     separador  :
;  Expresiones:   + - * / ^  ( )   = <> < > <= >=   SQR() ABS() INT()
;  Variables:     A..Z y A0..Z9 (numericas), A$..Z$ (cadenas de 15 caracteres)
;  Ctrl-C detiene el programa.
;  Las rutinas de entrada y salida (IOINIT, OUTRAW, INRAW, POLLRAW) estan en
;  el archivo de la tarjeta (io_sxb.s).
; ==========================================================================

; ---- pagina cero
TXP    = $10        ; apuntador al texto
CURL   = $12        ; registro de la linea en ejecucion (0 = modo directo)
PEND   = $14        ; marca de fin del programa
P1     = $16
P2     = $18
P3     = $1A
SRC    = $1C
DST    = $1E
CNT    = $20
KWP    = $22
VPTR   = $24
LVAR   = $26
FVAR   = $28
MSGP   = $2A
ERRP   = $2C
LNUM   = $2E
FAC    = $30        ; acumulador (4)
ARG    = $34        ; segundo operando (4)
TMP    = $38        ; (4)
M2     = $3C        ; multiplicando (4)
DIVR   = $40        ; divisor (4)
REM    = $44        ; residuo (4)
PROD   = $48        ; producto / dividendo / cociente (8)
SQN    = $50        ; raiz cuadrada (8 + 8 + 8 + 8)
SQR_   = $58
SQB    = $60
SQT    = $68
POWB   = $70        ; base de ^ (4)
SGN    = $74
POS    = $75        ; columna de la terminal
VSP    = $76
GSP    = $77
FSP    = $78
T1     = $79
T2     = $7A
T3     = $7B
VTYPE  = $7C
LTYPE  = $7D
JMPF   = $7E
SEPF   = $7F
KWI    = $80
LLEN   = $81
PEEK   = $82
PEEKF  = $83
POWN   = $84
POWS   = $85
FX     = $86
NEGF_  = $87
SAVT   = $88        ; (2)
OPR    = $8A
LASTCR = $8B        ; el ultimo caracter fue CR (para ignorar el LF de CR LF)

; ---- memoria
VARS   = $6C00      ; 286 variables x 4 bytes
SVARS  = $7080      ; 26 cadenas x 16 bytes
VSTK   = $7300      ; pila de valores (64 x 4)
GSTK   = $7400      ; pila de GOSUB (16 x 4)
FSTK   = $7440      ; pila de FOR (8 x 14)
IBUF   = $7500      ; linea de comando
INBUF  = $7560      ; respuesta de INPUT
SBUF   = $75C0
SBUF2  = $75D0
PROGTOP = $6BFF     ; ultimo byte para el programa BASIC

; ==========================================================================
COLD:   sei
        cld
        ldx #$FF
        txs
        jsr IOINIT
        lda #0
        sta PEEKF
        sta POS
        sta LASTCR
        jsr DONEW
        ldx #<M_HOLA
        ldy #>M_HOLA
        jsr PRSTR
WARM:   ldx #$FF
        txs
        cld
        lda #0
        sta CURL
        sta CURL+1
        sta VSP
        sta GSP
        sta FSP
        lda POS
        beq WM1
        jsr CRLF
WM1:    ldx #<M_OK
        ldy #>M_OK
        jsr PRSTR
MAINL:  lda #<IBUF
        sta P3
        lda #>IBUF
        sta P3+1
        jsr GETLINE
        lda #<IBUF
        sta TXP
        lda #>IBUF
        sta TXP+1
        jsr SKIPSP
        beq MAINL
        jsr ISDIG
        bcc DIRECT
        jsr GETLNUM
        jsr STORELN
        jmp MAINL
DIRECT: jsr EXEC
        jmp WARM

; ---- ejecucion de instrucciones a partir de TXP
EXEC:   lda CURL
        ora CURL+1
        beq EX0
        jsr CHKBRK
EX0:    jsr SKIPSP
        beq ENDLN
        cmp #':'
        bne EX1
        jsr INCTXP
        jmp EXEC
EX1:    lda #0
        sta JMPF
        jsr STMT
        lda JMPF
        beq EX2
        jmp EXEC
EX2:    jsr SKIPSP
        beq ENDLN
        cmp #':'
        beq EX3
        jmp ERRSYN
EX3:    jsr INCTXP
        jmp EXEC
ENDLN:  lda CURL
        ora CURL+1
        bne NEXTLN
        rts
NEXTLN: ldy #0
        lda (CURL),y
        clc
        adc CURL
        sta CURL
        bcc NL1
        inc CURL+1
NL1:    ldy #0
        lda (CURL),y
        beq PROGFIN
        jsr SETTXP
        jmp EXEC
PROGFIN: jmp WARM

SETTXP: clc
        lda CURL
        adc #3
        sta TXP
        lda CURL+1
        adc #0
        sta TXP+1
        rts

; ---- despacho de una instruccion
STMT:   lda #<KWSTMT
        sta KWP
        lda #>KWSTMT
        sta KWP+1
        jsr KWMATCH
        bcs ST1
        jmp STLET
ST1:    asl A
        tax
        lda STTAB,x
        sta P3
        lda STTAB+1,x
        sta P3+1
        jmp (P3)

STTAB:  .word STPRINT, STPRINT, STINPUT, STLET, STIF, STGOTO, STGOSUB, STRET
        .word STFOR, STNEXT, STEND, STSTOP, STREM, STRUN, STLIST, STNEW, STBYE

KWSTMT: .byte "PRINT", 0, "?", 0, "INPUT", 0, "LET", 0, "IF", 0, "GOTO", 0
        .byte "GOSUB", 0, "RETURN", 0, "FOR", 0, "NEXT", 0, "END", 0, "STOP", 0
        .byte "REM", 0, "RUN", 0, "LIST", 0, "NEW", 0, "BYE", 0, 0
KWFN:   .byte "SQR(", 0, "ABS(", 0, "INT(", 0, 0
KWTHEN: .byte "THEN", 0, 0
KWTO:   .byte "TO", 0, 0
KWSTEP: .byte "STEP", 0, 0

; ---- busca una palabra clave de la tabla KWP en TXP: C=1, A=indice
KWMATCH: jsr SKIPSP
        lda #0
        sta KWI
KM0:    ldy #0
        lda (KWP),y
        beq KMNO
KM1:    lda (KWP),y
        beq KMSI
        cmp (TXP),y
        bne KMSALTA
        iny
        bne KM1
KMSALTA: lda (KWP),y
        beq KM2
        iny
        bne KMSALTA
KM2:    iny
        tya
        clc
        adc KWP
        sta KWP
        bcc KM3
        inc KWP+1
KM3:    inc KWI
        jmp KM0
KMSI:   tya
        clc
        adc TXP
        sta TXP
        bcc KM4
        inc TXP+1
KM4:    lda KWI
        sec
        rts
KMNO:   clc
        rts

; ==========================================================================
;  Instrucciones
; ==========================================================================
STREM:  jmp SKIPEOL

STEND:  jmp WARM

STSTOP: lda POS
        beq SS1
        jsr CRLF
SS1:    ldx #<M_STOP
        ldy #>M_STOP
        jsr PRSTR
        jsr PRLINEA
        jsr CRLF
        jmp WARM

STBYE:  jmp ($FFFC)

STNEW:  jsr DONEW
        jmp WARM

DONEW:  lda #<PSTART
        sta PEND
        lda #>PSTART
        sta PEND+1
        ldy #0
        tya
        sta (PEND),y
        jmp CLRVARS

CLRVARS: lda #<VARS
        sta P1
        lda #>VARS
        sta P1+1
        ldx #7              ; $6C00-$72FF: variables y cadenas
        ldy #0
        tya
CV1:    sta (P1),y
        iny
        bne CV1
        inc P1+1
        dex
        bne CV1
        rts

STRUN:  jsr CLRVARS
        lda #0
        sta GSP
        sta FSP
        sta VSP
        lda #<PSTART
        sta CURL
        lda #>PSTART
        sta CURL+1
        ldy #0
        lda (CURL),y
        bne SR1
        jmp WARM
SR1:    jsr SETTXP
        lda #1
        sta JMPF
        rts

STLIST: lda #<PSTART
        sta P1
        lda #>PSTART
        sta P1+1
LS1:    ldy #0
        lda (P1),y
        beq LSFIN
        jsr CHKBRK
        ldy #1
        lda (P1),y
        sta TMP
        iny
        lda (P1),y
        sta TMP+1
        lda #0
        sta TMP+2
        sta TMP+3
        jsr PRDEC32
        lda #' '
        jsr CHOUT
        ldy #3
LS2:    lda (P1),y
        beq LS3
        jsr CHOUT
        iny
        bne LS2
LS3:    jsr CRLF
        ldy #0
        lda (P1),y
        clc
        adc P1
        sta P1
        bcc LS1
        inc P1+1
        jmp LS1
LSFIN:  rts

STGOTO: jsr SKIPSP
        jsr GETLNUM
DOGOTO: jsr FINDGE
        cmp #0
        beq DG1
        jmp ERRLIN
DG1:    lda P1
        sta CURL
        lda P1+1
        sta CURL+1
        jsr SETTXP
        lda #1
        sta JMPF
        rts

STGOSUB: jsr SKIPSP
        jsr GETLNUM
        ldx GSP
        cpx #64
        bcc GS1
        jmp ERRPILA
GS1:    lda TXP
        sta GSTK,x
        lda TXP+1
        sta GSTK+1,x
        lda CURL
        sta GSTK+2,x
        lda CURL+1
        sta GSTK+3,x
        inx
        inx
        inx
        inx
        stx GSP
        jmp DOGOTO

STRET:  ldx GSP
        bne RT1
        jmp ERRRET
RT1:    dex
        dex
        dex
        dex
        stx GSP
        lda GSTK,x
        sta TXP
        lda GSTK+1,x
        sta TXP+1
        lda GSTK+2,x
        sta CURL
        lda GSTK+3,x
        sta CURL+1
        rts

STIF:   jsr EVAL
        lda #<KWTHEN
        sta KWP
        lda #>KWTHEN
        sta KWP+1
        jsr KWMATCH
        bcs IF1
        jmp ERRSYN
IF1:    lda FAC
        ora FAC+1
        ora FAC+2
        ora FAC+3
        bne IF2
        jmp SKIPEOL
IF2:    jsr SKIPSP
        jsr ISDIG
        bcc IF3
        jsr GETLNUM
        jmp DOGOTO
IF3:    jmp STMT

; ---- LET y asignacion implicita
STLET:  jsr GETVAR
        lda VPTR
        sta LVAR
        lda VPTR+1
        sta LVAR+1
        lda VTYPE
        sta LTYPE
        lda #'='
        jsr EXPECT
        lda LTYPE
        bne LT1
        jsr EVAL
        jmp STOREL
LT1:    lda LVAR
        sta P3
        lda LVAR+1
        sta P3+1
        jmp STRGET

STOREL: ldy #3
SL0:    lda FAC,y
        sta (LVAR),y
        dey
        bpl SL0
        rts

; ---- FOR v = a TO b [STEP c]
STFOR:  jsr GETVAR
        lda VTYPE
        beq FR0
        jmp ERRTIPO
FR0:    lda VPTR
        sta LVAR
        lda VPTR+1
        sta LVAR+1
        lda #'='
        jsr EXPECT
        jsr EVAL
        jsr STOREL
        lda #<KWTO
        sta KWP
        lda #>KWTO
        sta KWP+1
        jsr KWMATCH
        bcs FR1
        jmp ERRSYN
FR1:    jsr EVAL
        jsr PUSHF
        lda #<KWSTEP
        sta KWP
        lda #>KWSTEP
        sta KWP+1
        jsr KWMATCH
        bcc FR2
        jsr EVAL
        jmp FR3
FR2:    lda #100
        sta FAC
        lda #0
        sta FAC+1
        sta FAC+2
        sta FAC+3
FR3:    jsr POPA
        lda LVAR
        sta FVAR
        lda LVAR+1
        sta FVAR+1
        jsr FINDFOR
        bcc FR4
        stx FSP
FR4:    ldx FSP
        cpx #112
        bcc FR5
        jmp ERRPILA
FR5:    lda FVAR
        sta FSTK,x
        lda FVAR+1
        sta FSTK+1,x
        ldy #0
FR6:    lda ARG,y
        sta FSTK+2,x
        lda FAC,y
        sta FSTK+6,x
        inx
        iny
        cpy #4
        bne FR6
        ldx FSP
        lda TXP
        sta FSTK+10,x
        lda TXP+1
        sta FSTK+11,x
        lda CURL
        sta FSTK+12,x
        lda CURL+1
        sta FSTK+13,x
        txa
        clc
        adc #14
        sta FSP
        rts

FINDFOR: ldx FSP
FF1:    cpx #0
        beq FFNO
        txa
        sec
        sbc #14
        tax
        lda FSTK,x
        cmp FVAR
        bne FF1
        lda FSTK+1,x
        cmp FVAR+1
        bne FF1
        sec
        rts
FFNO:   clc
        rts

STNEXT: ldx FSP
        bne NX0
        jmp ERRNEXT
NX0:    jsr SKIPSP
        jsr ISLET
        bcc NX1
        jsr GETVAR
        lda VPTR
        sta FVAR
        lda VPTR+1
        sta FVAR+1
        jsr FINDFOR
        bcs NX01
        jmp ERRNEXT
NX01:   txa
        clc
        adc #14
        sta FSP
NX1:    lda FSP
        sec
        sbc #14
        sta FX
        tax
        lda FSTK,x
        sta P2
        lda FSTK+1,x
        sta P2+1
        ldy #0
NX2:    lda (P2),y
        sta ARG,y
        lda FSTK+6,x
        sta FAC,y
        inx
        iny
        cpy #4
        bne NX2
        jsr ADDAF
        ldy #3
NX3:    lda FAC,y
        sta (P2),y
        sta ARG,y
        dey
        bpl NX3
        ldx FX
        ldy #0
NX4:    lda FSTK+2,x
        sta FAC,y
        inx
        iny
        cpy #4
        bne NX4
        jsr CMPAF
        sta T1
        ldx FX
        lda FSTK+9,x
        bmi NXNEG
        lda T1
        cmp #1
        beq NXFIN
        jmp NXOTRA
NXNEG:  lda T1
        cmp #$FF
        beq NXFIN
NXOTRA: lda FSTK+10,x
        sta TXP
        lda FSTK+11,x
        sta TXP+1
        lda FSTK+12,x
        sta CURL
        lda FSTK+13,x
        sta CURL+1
        rts
NXFIN:  stx FSP
        rts

; ---- PRINT
STPRINT: lda #0
        sta SEPF
PR0:    jsr SKIPSP
        beq PRFIN
        cmp #':'
        beq PRFIN
        cmp #59
        bne PR1
        jsr INCTXP
        lda #1
        sta SEPF
        jmp PR0
PR1:    cmp #','
        bne PR2
        jsr INCTXP
        jsr TAB14
        lda #1
        sta SEPF
        jmp PR0
PR2:    lda #0
        sta SEPF
        jsr ISSTR
        bcc PRNUM_
        ldy #0
        lda (TXP),y
        cmp #'"'
        bne PRSV
        jsr PRLIT
        jmp PR0
PRSV:   jsr GETVAR
        jsr PRSVAR
        jmp PR0
PRNUM_: jsr EVAL
        jsr PRNUM
        jmp PR0
PRFIN:  lda SEPF
        bne PRX
        jsr CRLF
PRX:    rts

PRLIT:  jsr INCTXP
PL1:    ldy #0
        lda (TXP),y
        beq PLX
        cmp #'"'
        beq PLQ
        jsr CHOUT
        jsr INCTXP
        jmp PL1
PLQ:    jsr INCTXP
PLX:    rts

PRSVAR: ldy #0
        lda (VPTR),y
        sta T2
PV1:    cpy T2
        beq PVX
        iny
        lda (VPTR),y
        jsr CHOUT
        jmp PV1
PVX:    rts

TAB14:  lda #' '
        jsr CHOUT
        lda POS
TB1:    cmp #14
        bcc TB2
        sbc #14
        jmp TB1
TB2:    cmp #0
        bne TAB14
        rts

; ---- INPUT ["texto";] var [, var]
STINPUT: jsr SKIPSP
        cmp #'"'
        bne IN0
        jsr PRLIT
        jsr SKIPSP
        cmp #59
        beq INSEP
        cmp #','
        bne IN0
INSEP:  jsr INCTXP
IN0:    jsr GETVAR
        lda VPTR
        sta LVAR
        lda VPTR+1
        sta LVAR+1
        lda VTYPE
        sta LTYPE
IN2:    lda #'?'
        jsr CHOUT
        lda #' '
        jsr CHOUT
        lda #<INBUF
        sta P3
        lda #>INBUF
        sta P3+1
        jsr GETLINE
        lda LTYPE
        bne INSTR
        lda TXP
        sta SAVT
        lda TXP+1
        sta SAVT+1
        lda #<INBUF
        sta TXP
        lda #>INBUF
        sta TXP+1
        lda #0
        sta NEGF_
        jsr SKIPSP
        cmp #45
        bne IN3
        lda #1
        sta NEGF_
        jsr INCTXP
        jmp IN4
IN3:    cmp #43
        bne IN4
        jsr INCTXP
IN4:    ldy #0
        lda (TXP),y
        cmp #'.'
        beq IN5
        jsr ISDIG
        bcc INMAL
IN5:    jsr GETNUM
        jsr SKIPSP
        bne INMAL
        lda NEGF_
        beq IN6
        jsr NEGF
IN6:    lda SAVT
        sta TXP
        lda SAVT+1
        sta TXP+1
        jsr STOREL
        jmp INSIG
INMAL:  lda SAVT
        sta TXP
        lda SAVT+1
        sta TXP+1
        ldx #<M_REPITA
        ldy #>M_REPITA
        jsr PRSTR
        jmp IN2
INSTR:  ldy #0
IS1:    lda INBUF,y
        beq IS2
        cpy #15
        bcs IS2
        iny
        sta (LVAR),y
        jmp IS1
IS2:    tya
        ldy #0
        sta (LVAR),y
INSIG:  jsr SKIPSP
        cmp #','
        bne INX
        jsr INCTXP
        jmp IN0
INX:    rts

; ==========================================================================
;  Expresiones (resultado en FAC)
; ==========================================================================
EVAL:   jsr ISSTR
        bcc EV0
        jmp ESTR
EV0:    jsr EADD
        jsr SKIPSP
        ldx #1
        cmp #'='
        beq EVOP
        cmp #'<'
        bne EV2
        ldy #1
        lda (TXP),y
        ldx #2
        cmp #'>'
        beq EVOP2
        ldx #5
        cmp #'='
        beq EVOP2
        ldx #3
        bne EVOP
EV2:    cmp #'>'
        bne EVX
        ldy #1
        lda (TXP),y
        ldx #6
        cmp #'='
        beq EVOP2
        ldx #4
        bne EVOP
EVOP2:  jsr INCTXP
EVOP:   jsr INCTXP
        txa
        pha
        jsr PUSHF
        jsr EADD
        jsr POPA
        jsr CMPAF
        sta T1
        pla
        tax
        lda T1
        cpx #1
        bne EO2
        cmp #0
        beq VERD
        bne FALSO
EO2:    cpx #2
        bne EO3
        cmp #0
        bne VERD
        beq FALSO
EO3:    cpx #3
        bne EO4
        cmp #$FF
        beq VERD
        bne FALSO
EO4:    cpx #4
        bne EO5
        cmp #1
        beq VERD
        bne FALSO
EO5:    cpx #5
        bne EO6
        cmp #1
        bne VERD
        beq FALSO
EO6:    cmp #$FF
        bne VERD
FALSO:  lda #0
        sta FAC
        beq VF1
VERD:   lda #100
        sta FAC
VF1:    lda #0
        sta FAC+1
        sta FAC+2
        sta FAC+3
EVX:    rts

; ---- comparacion de cadenas: s1 = s2  o  s1 <> s2
ESTR:   lda #<SBUF
        sta P3
        lda #>SBUF
        sta P3+1
        jsr STRGET
        jsr SKIPSP
        ldx #1
        cmp #'='
        beq ES1
        cmp #'<'
        bne ESMAL
        ldy #1
        lda (TXP),y
        cmp #'>'
        bne ESMAL
        jsr INCTXP
        ldx #2
ES1:    jsr INCTXP
        txa
        pha
        lda #<SBUF2
        sta P3
        lda #>SBUF2
        sta P3+1
        jsr STRGET
        pla
        tax
        ldy #0
        lda SBUF
        cmp SBUF2
        bne ESNE
        sta T2
ES2:    cpy T2
        beq ESEQ
        iny
        lda SBUF,y
        cmp SBUF2,y
        beq ES2
ESNE:   cpx #2
        beq VERD
        bne FALSO
ESEQ:   cpx #1
        beq VERD
        bne FALSO
ESMAL:  jmp ERRSYN

; ---- suma y resta
EADD:   jsr EMUL
EA1:    jsr SKIPSP
        cmp #43
        beq EAMAS
        cmp #45
        beq EAMEN
        rts
EAMAS:  jsr INCTXP
        jsr PUSHF
        jsr EMUL
        jsr POPA
        jsr ADDAF
        jmp EA1
EAMEN:  jsr INCTXP
        jsr PUSHF
        jsr EMUL
        jsr POPA
        jsr SUBAF
        jmp EA1

; ---- producto y cociente
EMUL:   jsr EUN
EM1:    jsr SKIPSP
        cmp #'*'
        beq EMPOR
        cmp #'/'
        beq EMENT
        rts
EMPOR:  jsr INCTXP
        jsr PUSHF
        jsr EUN
        jsr POPA
        jsr MULAF
        jmp EM1
EMENT:  jsr INCTXP
        jsr PUSHF
        jsr EUN
        jsr POPA
        jsr DIVAF
        jmp EM1

; ---- signo y potencia
EUN:    jsr SKIPSP
        cmp #45
        bne EU1
        jsr INCTXP
        jsr EUN
        jmp NEGF
EU1:    cmp #43
        bne EU2
        jsr INCTXP
        jmp EUN
EU2:    jsr PRIM
        jsr SKIPSP
        cmp #'^'
        bne EU3
        jsr INCTXP
        jsr PUSHF
        jsr EUN
        jsr POPA
        jmp POWER
EU3:    rts

; ---- numero, variable, parentesis o funcion
PRIM:   jsr SKIPSP
        cmp #'('
        bne PM1
        jsr INCTXP
        jsr EVAL
        lda #')'
        jmp EXPECT
PM1:    cmp #'.'
        beq PMNUM
        jsr ISDIG
        bcs PMNUM
        jsr ISLET
        bcs PM2
        jmp ERRSYN
PM2:    lda #<KWFN
        sta KWP
        lda #>KWFN
        sta KWP+1
        jsr KWMATCH
        bcc PMVAR
        pha
        jsr EVAL
        lda #')'
        jsr EXPECT
        pla
        cmp #0
        bne PM3
        jmp FNSQR
PM3:    cmp #1
        bne PM4
        jmp ABSF
PM4:    jmp FNINT
PMNUM:  jmp GETNUM
PMVAR:  jsr GETVAR
        lda VTYPE
        beq PM5
        jmp ERRTIPO
PM5:    ldy #3
PM6:    lda (VPTR),y
        sta FAC,y
        dey
        bpl PM6
        rts

; ---- copia una cadena (literal o variable) a (P3)
STRGET: jsr SKIPSP
        cmp #'"'
        beq SGLIT
        jsr ISLET
        bcs SG0
        jmp ERRSYN
SG0:    jsr GETVAR
        lda VTYPE
        bne SG1
        jmp ERRTIPO
SG1:    ldy #0
        lda (VPTR),y
        sta T2
SG2:    lda (VPTR),y
        sta (P3),y
        cpy T2
        beq SGX
        iny
        jmp SG2
SGX:    rts
SGLIT:  jsr INCTXP
        lda #0
        sta T2
SGL1:   ldy #0
        lda (TXP),y
        beq SGLE
        cmp #'"'
        beq SGLQ
        ldy T2
        cpy #15
        bcs SGL2
        iny
        sta (P3),y
        sty T2
SGL2:   jsr INCTXP
        jmp SGL1
SGLQ:   jsr INCTXP
SGLE:   ldy #0
        lda T2
        sta (P3),y
        rts

ISSTR:  jsr SKIPSP
        cmp #'"'
        beq ISSI
        jsr ISLET
        bcc ISNO
        ldy #1
        lda (TXP),y
        cmp #'$'
        beq ISSI
ISNO:   clc
        rts
ISSI:   sec
        rts

; ---- variable en TXP: VPTR = direccion, VTYPE = 0 numero, 1 cadena
GETVAR: jsr SKIPSP
        jsr ISLET
        bcs GV0
        jmp ERRSYN
GV0:    sec
        sbc #'A'
        sta T1
        jsr INCTXP
        lda #0
        sta T2
        sta VTYPE
        ldy #0
        lda (TXP),y
        cmp #'$'
        beq GVS
        jsr ISDIG
        bcc GVN
        sec
        sbc #47
        sta T2
        jsr INCTXP
GVN:    lda #0
        sta VPTR+1
        lda T2
        sta VPTR
        ldx T1
        beq GV2
GV1:    clc
        lda VPTR
        adc #11
        sta VPTR
        bcc GV1B
        inc VPTR+1
GV1B:   dex
        bne GV1
GV2:    asl VPTR
        rol VPTR+1
        asl VPTR
        rol VPTR+1
        clc
        lda VPTR
        adc #<VARS
        sta VPTR
        lda VPTR+1
        adc #>VARS
        sta VPTR+1
        rts
GVS:    jsr INCTXP
        lda #1
        sta VTYPE
        lda T1
        sta VPTR
        lda #0
        sta VPTR+1
        ldx #4
GVS1:   asl VPTR
        rol VPTR+1
        dex
        bne GVS1
        clc
        lda VPTR
        adc #<SVARS
        sta VPTR
        lda VPTR+1
        adc #>SVARS
        sta VPTR+1
        rts

; ---- numero decimal en TXP -> FAC (centesimas)
GETNUM: lda #0
        sta FAC
        sta FAC+1
        sta FAC+2
        sta FAC+3
        sta T3
GN1:    ldy #0
        lda (TXP),y
        jsr ISDIG
        bcc GN2
        and #$0F
        pha
        jsr MUL10
        pla
        clc
        adc FAC
        sta FAC
        bcc GN1A
        inc FAC+1
        bne GN1A
        inc FAC+2
GN1A:   lda FAC+3
        bne GNOVF
        lda FAC+2
        bmi GNOVF
        jsr INCTXP
        jmp GN1
GNOVF:  jmp ERROVF
GN2:    cmp #'.'
        bne GN5
        jsr INCTXP
        ldy #0
        lda (TXP),y
        jsr ISDIG
        bcc GN5
        and #$0F
        sta T3
        asl T3
        asl A
        asl A
        asl A
        clc
        adc T3
        sta T3
        jsr INCTXP
        ldy #0
        lda (TXP),y
        jsr ISDIG
        bcc GN5
        and #$0F
        clc
        adc T3
        sta T3
GN4:    jsr INCTXP
        ldy #0
        lda (TXP),y
        jsr ISDIG
        bcs GN4
GN5:    jsr MUL10
        jsr MUL10
        clc
        lda FAC
        adc T3
        sta FAC
        bcc GN6
        inc FAC+1
        bne GN6
        inc FAC+2
        bne GN6
        inc FAC+3
GN6:    rts

; FAC = FAC * 10 (sin signo)
MUL10:  ldx #3
MU0:    lda FAC,x
        sta TMP,x
        dex
        bpl MU0
        jsr SHLF
        jsr SHLF
        clc
        ldx #0
        ldy #4
MU1:    lda FAC,x
        adc TMP,x
        sta FAC,x
        inx
        dey
        bne MU1
SHLF:   asl FAC
        rol FAC+1
        rol FAC+2
        rol FAC+3
        rts

; ---- numero de linea en TXP -> LNUM
GETLNUM: ldy #0
        lda (TXP),y
        jsr ISDIG
        bcs GL0
        jmp ERRSYN
GL0:    lda #0
        sta LNUM
        sta LNUM+1
GLN1:   ldy #0
        lda (TXP),y
        jsr ISDIG
        bcc GLNX
        and #$0F
        sta T1
        lda LNUM
        sta TMP
        lda LNUM+1
        sta TMP+1
        asl LNUM
        rol LNUM+1
        bcs GLOVF
        asl LNUM
        rol LNUM+1
        bcs GLOVF
        clc
        lda LNUM
        adc TMP
        sta LNUM
        lda LNUM+1
        adc TMP+1
        sta LNUM+1
        bcs GLOVF
        asl LNUM
        rol LNUM+1
        bcs GLOVF
        clc
        lda LNUM
        adc T1
        sta LNUM
        bcc GLN2
        inc LNUM+1
        beq GLOVF
GLN2:   jsr INCTXP
        jmp GLN1
GLNX:   lda LNUM
        ora LNUM+1
        beq GLOVF
        rts
GLOVF:  jmp ERRSYN

; ==========================================================================
;  Aritmetica de 32 bits con signo (centesimas)
; ==========================================================================
ADDAF:  clc
        lda ARG
        adc FAC
        sta FAC
        lda ARG+1
        adc FAC+1
        sta FAC+1
        lda ARG+2
        adc FAC+2
        sta FAC+2
        lda ARG+3
        adc FAC+3
        sta FAC+3
        bvs AOVF
        rts
AOVF:   jmp ERROVF

SUBAF:  sec
        lda ARG
        sbc FAC
        sta FAC
        lda ARG+1
        sbc FAC+1
        sta FAC+1
        lda ARG+2
        sbc FAC+2
        sta FAC+2
        lda ARG+3
        sbc FAC+3
        sta FAC+3
        bvs AOVF
        rts

NEGF:   sec
        lda #0
        sbc FAC
        sta FAC
        lda #0
        sbc FAC+1
        sta FAC+1
        lda #0
        sbc FAC+2
        sta FAC+2
        lda #0
        sbc FAC+3
        sta FAC+3
        rts

ABSF:   lda FAC+3
        bpl ABX
        jmp NEGF
ABX:    rts

ABSA:   lda ARG+3
        bpl ABX
        sec
        lda #0
        sbc ARG
        sta ARG
        lda #0
        sbc ARG+1
        sta ARG+1
        lda #0
        sbc ARG+2
        sta ARG+2
        lda #0
        sbc ARG+3
        sta ARG+3
        rts

; compara ARG con FAC: A = 0 iguales, 1 ARG > FAC, $FF ARG < FAC
CMPAF:  sec
        lda ARG
        sbc FAC
        sta TMP
        lda ARG+1
        sbc FAC+1
        sta TMP+1
        lda ARG+2
        sbc FAC+2
        sta TMP+2
        lda ARG+3
        sbc FAC+3
        sta TMP+3
        bvc CM1
        eor #$80
CM1:    bmi CMMEN
        lda TMP
        ora TMP+1
        ora TMP+2
        ora TMP+3
        beq CMX
        lda #1
CMX:    rts
CMMEN:  lda #$FF
        rts

SIGNOS: lda ARG+3
        eor FAC+3
        sta SGN
        jsr ABSA
        jmp ABSF

; FAC = ARG * FAC / 100 (redondeado)
MULAF:  jsr SIGNOS
        ldx #3
MA1:    lda ARG,x
        sta PROD,x
        lda FAC,x
        sta M2,x
        dex
        bpl MA1
        jsr MUL32
        lda #50
        jsr SUMAPROD
        jsr DIV100
        jmp AJUSTA

; FAC = ARG * 100 / FAC (redondeado)
DIVAF:  lda FAC
        ora FAC+1
        ora FAC+2
        ora FAC+3
        bne DA0
        jmp ERRDIV0
DA0:    jsr SIGNOS
        ldx #3
DA1:    lda FAC,x
        sta DIVR,x
        lda ARG,x
        sta PROD,x
        dex
        bpl DA1
        jsr PON100
        jsr MUL32
        lda DIVR+3          ; suma DIVR/2 para redondear
        lsr A
        sta TMP+3
        lda DIVR+2
        ror A
        sta TMP+2
        lda DIVR+1
        ror A
        sta TMP+1
        lda DIVR
        ror A
        sta TMP
        lda #0              ; TMP+4..7 (= M2) en cero
        sta M2
        sta M2+1
        sta M2+2
        sta M2+3
        clc
        ldx #0
        ldy #8
DA2:    lda PROD,x
        adc TMP,x
        sta PROD,x
        inx
        dey
        bne DA2
        jsr DIV64
        jmp AJUSTA

PON100: lda #100
        sta M2
        lda #0
        sta M2+1
        sta M2+2
        sta M2+3
        rts

; PROD += A (8 bytes)
SUMAPROD: clc
        adc PROD
        sta PROD
        ldx #1
        ldy #7
SP1:    lda PROD,x
        adc #0
        sta PROD,x
        inx
        dey
        bne SP1
        rts

; PROD = PROD / 100, REM = residuo
DIV100: lda #100
        sta DIVR
        lda #0
        sta DIVR+1
        sta DIVR+2
        sta DIVR+3
        jmp DIV64

; cociente en PROD -> FAC con el signo SGN (error si no cabe)
AJUSTA: lda PROD+4
        ora PROD+5
        ora PROD+6
        ora PROD+7
        bne AJOVF
        lda PROD+3
        bmi AJOVF
        ldx #3
AJ1:    lda PROD,x
        sta FAC,x
        dex
        bpl AJ1
        lda SGN
        bpl AJX
        jmp NEGF
AJX:    rts
AJOVF:  jmp ERROVF

; PROD(8) = PROD(4 bajos) * M2(4), sin signo
MUL32:  lda #0
        sta PROD+4
        sta PROD+5
        sta PROD+6
        sta PROD+7
        ldy #32
ML1:    lda PROD
        and #1
        beq ML2
        clc
        lda PROD+4
        adc M2
        sta PROD+4
        lda PROD+5
        adc M2+1
        sta PROD+5
        lda PROD+6
        adc M2+2
        sta PROD+6
        lda PROD+7
        adc M2+3
        sta PROD+7
        jmp ML3
ML2:    clc
ML3:    ror PROD+7
        ror PROD+6
        ror PROD+5
        ror PROD+4
        ror PROD+3
        ror PROD+2
        ror PROD+1
        ror PROD
        dey
        bne ML1
        rts

; PROD(8) = PROD / DIVR(4), REM = residuo
DIV64:  lda #0
        sta REM
        sta REM+1
        sta REM+2
        sta REM+3
        ldy #64
DV1:    asl PROD
        rol PROD+1
        rol PROD+2
        rol PROD+3
        rol PROD+4
        rol PROD+5
        rol PROD+6
        rol PROD+7
        rol REM
        rol REM+1
        rol REM+2
        rol REM+3
        sec
        lda REM
        sbc DIVR
        sta TMP
        lda REM+1
        sbc DIVR+1
        sta TMP+1
        lda REM+2
        sbc DIVR+2
        sta TMP+2
        lda REM+3
        sbc DIVR+3
        bcc DV2
        sta REM+3
        lda TMP+2
        sta REM+2
        lda TMP+1
        sta REM+1
        lda TMP
        sta REM
        inc PROD
DV2:    dey
        bne DV1
        rts

; FAC -> PROD (8 bytes, sin signo)
FAPROD: ldx #3
FP1:    lda FAC,x
        sta PROD,x
        lda #0
        sta PROD+4,x
        dex
        bpl FP1
        rts

; ---- INT(): parte entera hacia abajo
FNINT:  lda FAC+3
        sta SGN
        jsr ABSF
        jsr FAPROD
        jsr DIV100
        lda SGN
        bpl FI1
        lda REM
        beq FI1
        inc PROD
        bne FI1
        inc PROD+1
        bne FI1
        inc PROD+2
        bne FI1
        inc PROD+3
FI1:    ldx #3
FI2:    lda PROD,x
        sta FAC,x
        dex
        bpl FI2
        jsr MUL10
        jsr MUL10
        lda SGN
        bpl FI3
        jmp NEGF
FI3:    rts

; ---- ARG ^ FAC (exponente entero)
POWER:  ldx #3
PW0:    lda ARG,x
        sta POWB,x
        dex
        bpl PW0
        lda FAC+3
        sta POWS
        jsr ABSF
        jsr FAPROD
        jsr DIV100
        lda PROD+1
        ora PROD+2
        ora PROD+3
        beq PW1
        jmp ERROVF
PW1:    lda PROD
        sta POWN
        lda #100
        sta FAC
        lda #0
        sta FAC+1
        sta FAC+2
        sta FAC+3
PW2:    lda POWN
        beq PW4
        ldx #3
PW3:    lda POWB,x
        sta ARG,x
        dex
        bpl PW3
        jsr MULAF
        dec POWN
        jmp PW2
PW4:    lda POWS
        bpl PWX
        lda #100
        sta ARG
        lda #0
        sta ARG+1
        sta ARG+2
        sta ARG+3
        jmp DIVAF
PWX:    rts

; ---- SQR(): raiz de FAC*100 con redondeo
FNSQR:  lda FAC+3
        bpl FS0
        jmp ERRARG
FS0:    jsr FAPROD
        jsr PON100
        jsr MUL32
        ldx #7
FS1:    lda PROD,x
        sta SQN,x
        lda #0
        sta SQR_,x
        sta SQB,x
        dex
        bpl FS1
        lda #$40
        sta SQB+7
        lda #32
        sta T3
FS2:    clc                 ; SQT = SQR_ + SQB
        ldx #0
        ldy #8
FS3:    lda SQR_,x
        adc SQB,x
        sta SQT,x
        inx
        dey
        bne FS3
        ldx #7              ; SQN >= SQT ?
FS4:    lda SQN,x
        cmp SQT,x
        bcc FSMEN
        bne FSMAY
        dex
        bpl FS4
FSMAY:  sec                 ; SQN -= SQT
        ldx #0
        ldy #8
FS5:    lda SQN,x
        sbc SQT,x
        sta SQN,x
        inx
        dey
        bne FS5
        jsr SQRSHR
        clc                 ; SQR_ += SQB
        ldx #0
        ldy #8
FS6:    lda SQR_,x
        adc SQB,x
        sta SQR_,x
        inx
        dey
        bne FS6
        jmp FS7
FSMEN:  jsr SQRSHR
FS7:    lsr SQB+7           ; SQB >>= 2
        ror SQB+6
        ror SQB+5
        ror SQB+4
        ror SQB+3
        ror SQB+2
        ror SQB+1
        ror SQB
        lsr SQB+7
        ror SQB+6
        ror SQB+5
        ror SQB+4
        ror SQB+3
        ror SQB+2
        ror SQB+1
        ror SQB
        dec T3
        bne FS2
        ldx #7              ; redondeo: si SQN > SQR_ suma 1
FS8:    lda SQN,x
        cmp SQR_,x
        bcc FS10
        bne FS9
        dex
        bpl FS8
        jmp FS10
FS9:    inc SQR_
        bne FS10
        inc SQR_+1
        bne FS10
        inc SQR_+2
FS10:   ldx #3
FS11:   lda SQR_,x
        sta FAC,x
        dex
        bpl FS11
        rts

SQRSHR: lsr SQR_+7
        ror SQR_+6
        ror SQR_+5
        ror SQR_+4
        ror SQR_+3
        ror SQR_+2
        ror SQR_+1
        ror SQR_
        rts

; ---- pila de valores
PUSHF:  ldx VSP
        cpx #252
        bcc PU1
        jmp ERRPILA
PU1:    lda FAC
        sta VSTK,x
        lda FAC+1
        sta VSTK+1,x
        lda FAC+2
        sta VSTK+2,x
        lda FAC+3
        sta VSTK+3,x
        inx
        inx
        inx
        inx
        stx VSP
        rts

POPA:   ldx VSP
        dex
        dex
        dex
        dex
        stx VSP
        lda VSTK,x
        sta ARG
        lda VSTK+1,x
        sta ARG+1
        lda VSTK+2,x
        sta ARG+2
        lda VSTK+3,x
        sta ARG+3
        rts

; ==========================================================================
;  Salida de numeros
; ==========================================================================
PRNUM:  lda FAC+3
        bpl PN1
        lda #45
        jsr CHOUT
        jsr NEGF
        jmp PN2
PN1:    lda #' '
        jsr CHOUT
PN2:    jsr FAPROD
        jsr DIV100
        lda REM
        sta T3
        ldx #3
PN3:    lda PROD,x
        sta TMP,x
        dex
        bpl PN3
        jsr PRDEC32
        lda T3
        beq PN9
        lda #'.'
        jsr CHOUT
        lda T3
        ldx #0
PN4:    cmp #10
        bcc PN5
        sbc #10
        inx
        jmp PN4
PN5:    sta T2
        txa
        ora #'0'
        jsr CHOUT
        lda T2
        beq PN9
        ora #'0'
        jsr CHOUT
PN9:    lda #' '
        jmp CHOUT

; imprime TMP (32 bits sin signo) en decimal
PRDEC32: lda #0
        sta T1
PD1:    jsr DIV10
        pha
        inc T1
        lda TMP
        ora TMP+1
        ora TMP+2
        ora TMP+3
        bne PD1
PD2:    pla
        ora #'0'
        jsr CHOUT
        dec T1
        bne PD2
        rts

; TMP = TMP / 10, A = residuo
DIV10:  lda #0
        ldx #32
D10A:   asl TMP
        rol TMP+1
        rol TMP+2
        rol TMP+3
        rol A
        cmp #10
        bcc D10B
        sbc #10
        inc TMP
D10B:   dex
        bne D10A
        rts

; imprime el numero de la linea en ejecucion
PRLINEA: ldy #1
        lda (CURL),y
        sta TMP
        iny
        lda (CURL),y
        sta TMP+1
        lda #0
        sta TMP+2
        sta TMP+3
        jmp PRDEC32

; ==========================================================================
;  Edicion del programa
; ==========================================================================
; busca la primera linea >= LNUM: P1 = registro, A = 0 igual, 1 mayor, 2 fin
FINDGE: lda #<PSTART
        sta P1
        lda #>PSTART
        sta P1+1
FG1:    ldy #0
        lda (P1),y
        beq FGFIN
        ldy #2
        lda (P1),y
        cmp LNUM+1
        bcc FGSIG
        bne FGMAY
        dey
        lda (P1),y
        cmp LNUM
        bcc FGSIG
        bne FGMAY
        lda #0
        rts
FGMAY:  lda #1
        rts
FGFIN:  lda #2
        rts
FGSIG:  ldy #0
        lda (P1),y
        clc
        adc P1
        sta P1
        bcc FG1
        inc P1+1
        jmp FG1

; guarda (o borra) la linea LNUM con el texto en TXP
STORELN: jsr SKIPSP
        ldy #0
SN1:    lda (TXP),y
        beq SN2
        iny
        bne SN1
SN2:    sty LLEN
        jsr FINDGE
        cmp #0
        bne SN3
        ldy #0              ; borrar la linea existente
        lda (P1),y
        sta T1
        clc
        adc P1
        sta SRC
        lda P1+1
        adc #0
        sta SRC+1
        lda P1
        sta DST
        lda P1+1
        sta DST+1
        sec
        lda PEND
        sbc SRC
        sta CNT
        lda PEND+1
        sbc SRC+1
        sta CNT+1
        inc CNT
        bne SN2B
        inc CNT+1
SN2B:   jsr MOVEDN
        sec
        lda PEND
        sbc T1
        sta PEND
        bcs SN3
        dec PEND+1
SN3:    lda LLEN
        bne SN4
        rts
SN4:    clc
        adc #4
        sta T1
        clc
        lda PEND
        adc T1
        sta P2
        lda PEND+1
        adc #0
        sta P2+1
        lda #>PROGTOP
        cmp P2+1
        bcc SNLLENA
        bne SN5
        lda #<PROGTOP
        cmp P2
        bcs SN5
SNLLENA: jmp ERRMEM
SN5:    lda P1              ; abre lugar: [P1..PEND] sube T1 bytes
        sta SRC
        lda P1+1
        sta SRC+1
        clc
        lda P1
        adc T1
        sta DST
        lda P1+1
        adc #0
        sta DST+1
        sec
        lda PEND
        sbc P1
        sta CNT
        lda PEND+1
        sbc P1+1
        sta CNT+1
        inc CNT
        bne SN6
        inc CNT+1
SN6:    jsr MOVEUP
        lda P2
        sta PEND
        lda P2+1
        sta PEND+1
        ldy #0
        lda T1
        sta (P1),y
        iny
        lda LNUM
        sta (P1),y
        iny
        lda LNUM+1
        sta (P1),y
        clc
        lda P1
        adc #3
        sta P2
        lda P1+1
        adc #0
        sta P2+1
        ldy #0
SN7:    lda (TXP),y
        sta (P2),y
        beq SN8
        iny
        bne SN7
SN8:    rts

; copia CNT bytes de SRC a DST hacia adelante
MOVEDN: ldy #0
MD1:    lda CNT
        ora CNT+1
        beq MDX
        lda (SRC),y
        sta (DST),y
        inc SRC
        bne MD2
        inc SRC+1
MD2:    inc DST
        bne MD3
        inc DST+1
MD3:    lda CNT
        bne MD4
        dec CNT+1
MD4:    dec CNT
        jmp MD1
MDX:    rts

; copia CNT bytes de SRC a DST empezando por el final
MOVEUP: clc
        lda SRC
        adc CNT
        sta SRC
        lda SRC+1
        adc CNT+1
        sta SRC+1
        clc
        lda DST
        adc CNT
        sta DST
        lda DST+1
        adc CNT+1
        sta DST+1
        ldy #0
MV1:    lda CNT
        ora CNT+1
        beq MVX
        lda SRC
        bne MV2
        dec SRC+1
MV2:    dec SRC
        lda DST
        bne MV3
        dec DST+1
MV3:    dec DST
        lda (SRC),y
        sta (DST),y
        lda CNT
        bne MV4
        dec CNT+1
MV4:    dec CNT
        jmp MV1
MVX:    rts

; ==========================================================================
;  Utilerias de texto
; ==========================================================================
SKIPSP: ldy #0
SK1:    lda (TXP),y
        cmp #' '
        bne SKX
        jsr INCTXP
        jmp SK1
SKX:    ora #0
        rts

INCTXP: inc TXP
        bne IT1
        inc TXP+1
IT1:    rts

SKIPEOL: ldy #0
SE1:    lda (TXP),y
        beq SEX
        jsr INCTXP
        jmp SE1
SEX:    rts

EXPECT: sta T1
        jsr SKIPSP
        cmp T1
        beq EXP1
        jmp ERRSYN
EXP1:   jmp INCTXP

ISDIG:  cmp #'0'
        bcc NOES
        cmp #':'
        bcs NOES
        sec
        rts
NOES:   clc
        rts

ISLET:  cmp #'A'
        bcc NOES
        cmp #'['
        bcs NOES
        sec
        rts

; lee una linea en (P3), con eco; la termina en 0 y pasa a mayusculas
GETLINE: ldy #0
GT1:    jsr CHIN
        cmp #13
        beq GTCR
        cmp #10
        bne GT0
        lda LASTCR          ; LF: fin de linea si no viene despues de CR
        beq GTFIN
        lda #0
        sta LASTCR
        jmp GT1
GT0:    pha
        lda #0
        sta LASTCR
        pla
        cmp #3
        bne GT2
        jsr CRLF
        jmp WARM
GT2:    cmp #8
        beq GTBS
        cmp #127
        beq GTBS
        cmp #' '
        bcc GT1
        cpy #80
        bcs GT1
        sta (P3),y
        iny
        jsr CHOUT
        jmp GT1
GTBS:   cpy #0
        beq GT1
        dey
        lda #8
        jsr CHOUT
        lda #' '
        jsr CHOUT
        lda #8
        jsr CHOUT
        jmp GT1
GTCR:   lda #1
        sta LASTCR
GTFIN:  lda #0
        sta (P3),y
        jsr CRLF
        ldy #0
        sty T2
GT3:    lda (P3),y
        beq GTX
        cmp #'"'
        bne GT4
        lda T2
        eor #1
        sta T2
        jmp GT5
GT4:    ldx T2
        bne GT5
        cmp #'a'
        bcc GT5
        cmp #'{'
        bcs GT5
        and #$DF
        sta (P3),y
GT5:    iny
        bne GT3
GTX:    rts

; ---- caracteres
CHOUT:  pha
        cmp #13
        bne CO1
        lda #0
        sta POS
        beq CO2
CO1:    cmp #' '
        bcc CO2
        inc POS
CO2:    pla
        jmp OUTRAW

CRLF:   lda #13
        jsr CHOUT
        lda #10
        jmp CHOUT

CHIN:   lda PEEKF
        beq CI1
        lda #0
        sta PEEKF
        lda PEEK
        rts
CI1:    jmp INRAW

; Ctrl-C detiene el programa; otra tecla queda guardada para INPUT
CHKBRK: lda PEEKF
        bne CB1
        jsr POLLRAW
        bcc CB1
        sta PEEK
        lda #1
        sta PEEKF
CB1:    lda PEEKF
        beq CBX
        lda PEEK
        cmp #3
        bne CBX
        lda #0
        sta PEEKF
        ldx #<E_BRK
        ldy #>E_BRK
        jmp ERROR
CBX:    rts

; imprime el texto terminado en 0 en X (bajo), Y (alto)
PRSTR:  stx MSGP
        sty MSGP+1
        ldy #0
PS1:    lda (MSGP),y
        beq PSX
        jsr CHOUT
        iny
        bne PS1
PSX:    rts

; ==========================================================================
;  Errores
; ==========================================================================
ERRSYN: ldx #<E_SYN
        ldy #>E_SYN
        jmp ERROR
ERRLIN: ldx #<E_LIN
        ldy #>E_LIN
        jmp ERROR
ERRDIV0: ldx #<E_DIV
        ldy #>E_DIV
        jmp ERROR
ERROVF: ldx #<E_OVF
        ldy #>E_OVF
        jmp ERROR
ERRMEM: ldx #<E_MEM
        ldy #>E_MEM
        jmp ERROR
ERRRET: ldx #<E_RET
        ldy #>E_RET
        jmp ERROR
ERRNEXT: ldx #<E_NEXT
        ldy #>E_NEXT
        jmp ERROR
ERRARG: ldx #<E_ARG
        ldy #>E_ARG
        jmp ERROR
ERRTIPO: ldx #<E_TIPO
        ldy #>E_TIPO
        jmp ERROR
ERRPILA: ldx #<E_PILA
        ldy #>E_PILA
ERROR:  stx ERRP
        sty ERRP+1
        lda POS
        beq ER1
        jsr CRLF
ER1:    lda #'?'
        jsr CHOUT
        ldx ERRP
        ldy ERRP+1
        jsr PRSTR
        lda CURL
        ora CURL+1
        beq ER2
        ldx #<M_EN
        ldy #>M_EN
        jsr PRSTR
        jsr PRLINEA
ER2:    jsr CRLF
        jmp WARM

M_HOLA: .byte 13, 10, "6502 BASIC - W65C816SXB  (numeros con 2 decimales)", 13, 10, 0
M_OK:   .byte "OK", 13, 10, 0
M_EN:   .byte " EN ", 0
M_STOP: .byte "DETENIDO EN ", 0
M_REPITA: .byte "?REPITA", 13, 10, 0
E_SYN:  .byte "ERROR DE SINTAXIS", 0
E_LIN:  .byte "LINEA NO EXISTE", 0
E_DIV:  .byte "DIVISION ENTRE CERO", 0
E_OVF:  .byte "DESBORDE", 0
E_MEM:  .byte "MEMORIA LLENA", 0
E_RET:  .byte "RETURN SIN GOSUB", 0
E_NEXT: .byte "NEXT SIN FOR", 0
E_ARG:  .byte "ARGUMENTO INVALIDO", 0
E_TIPO: .byte "TIPO DE DATO", 0
E_PILA: .byte "DEMASIADOS NIVELES", 0
E_BRK:  .byte "INTERRUMPIDO", 0
