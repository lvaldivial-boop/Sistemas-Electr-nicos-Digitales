* ==========================================================================
*  basic.asm  -  Intérprete BASIC para la computadora HC11 (AMIBA 7)
*
*  Se entra desde el monitor con el comando  B  (o G 1100).  Sale con BYE.
*  Números: enteros de 32 bits en CENTÉSIMAS (2 decimales), de
*  -21474836.47 a 21474836.47; constantes hasta 2000000.
*
*  Comandos:     RUN  LIST  NEW  BYE        nnn texto  (agrega/cambia línea)
*                                            nnn        (borra la línea)
*  Instrucciones: PRINT (o ?)  INPUT  LET  IF..THEN  GOTO  GOSUB  RETURN
*                 FOR..TO..STEP  NEXT  END  STOP  REM      separador  :
*  Expresiones:  + - * / ^  ( )   = <> < > <= >=   SQR( ) ABS( ) INT( )
*  Variables:    A..Z y A0..Z9 (numéricas),  A$..Z$ (cadenas de 15 car.)
*  Ctrl-C detiene el programa.
*
*  Memoria:  código $1100- , programa BASIC hasta $6EFF, pila $6F00-$6FFF,
*            variables y áreas de trabajo $7000-$7FEF.
* ==========================================================================
OUTCH   EQU   $0A03         ; rutinas del monitor
INCH    EQU   $0A06
MONITOR EQU   $0A00
SCSR    EQU   $102E
SCDR    EQU   $102F

PROGTOP EQU   $6EFF         ; último byte para el programa BASIC
PILA    EQU   $6FFF
VARS    EQU   $7000         ; 286 variables x 4 bytes  ($7000-$7477)
SVARS   EQU   $7480         ; 26 cadenas x 16 bytes    ($7480-$761F)
VSTK    EQU   $7620         ; pila de valores (32 x 4)
VSTKF   EQU   $76A0
GSTK    EQU   $76A0         ; pila de GOSUB (16 x 4)
GSTKF   EQU   $76E0
FSTK    EQU   $76E0         ; pila de FOR (8 x 14)
FSTKF   EQU   $7750
IBUF    EQU   $7750         ; línea de comando (84)
INBUF   EQU   $77B0         ; respuesta de INPUT (84)
SB1     EQU   $7810         ; cadenas temporales (SB2 = SB1+16)
SB2     EQU   $7820
* ---- variables del intérprete
TXP     EQU   $7830         ; apuntador al texto
CURL    EQU   $7832         ; línea en ejecución (0 = modo directo)
PEND    EQU   $7834         ; marca de fin del programa
VSP     EQU   $7836
GSP     EQU   $7838
FSP     EQU   $783A
KWP     EQU   $783C
TP2     EQU   $783E
TBP     EQU   $7840
FAC     EQU   $7842         ; acumulador (4)
ARG     EQU   $7846         ; segundo operando (4)
T4      EQU   $784A         ; (4)
LNUM    EQU   $784E
LNUM2   EQU   $7850
T16     EQU   $7852
SRC     EQU   $7854
DST     EQU   $7856
CNTW    EQU   $7858
POS     EQU   $785A
TS      EQU   $785C
TLEN    EQU   $785E
LPTR    EQU   $7860
ERRM    EQU   $7862
SDST    EQU   $7864
SSRC    EQU   $7866
VADR    EQU   $7868
GLP     EQU   $786A
QT      EQU   $786C
SVTXP   EQU   $786E
MAGIC   EQU   $7870
DEN     EQU   $7872         ; divisor de 16 bits para DIV32
REM     EQU   $7874
NUM     EQU   $7876         ; (4)
CNT     EQU   $787A
COL     EQU   $787B
JMPF    EQU   $787C
STOPF   EQU   $787D
EQLF    EQU   $787E
STRF    EQU   $787F
VLET    EQU   $7880
VSUB    EQU   $7881
NDIG    EQU   $7882
TMPB    EQU   $7883
SLEN    EQU   $7884
GLN     EQU   $7885
QUOTF   EQU   $7886
RELC    EQU   $7887
LTF     EQU   $7888
EQF     EQU   $7889
SGNF    EQU   $788A
NDEC    EQU   $788B
DOTF    EQU   $788C
FRAC    EQU   $788D
PRMF    EQU   $788E
NEGI    EQU   $788F
FLIM    EQU   $7890         ; (4)
FSTEP   EQU   $7894         ; (4)
BASEV   EQU   $7898         ; (4)
NPOW    EQU   $789C
RPOW    EQU   $789D
DIG     EQU   $78A0         ; (12)
* ---- aritmética de 64 bits:  [REMD 4][DVD 8] contiguos
REMD    EQU   $78B0
DVD     EQU   $78B4         ; dividendo / producto (8)
DVS     EQU   $78BC         ; divisor (4)
TRY     EQU   $78C0         ; (4)
MC      EQU   $78C4         ; multiplicando (4)
NSAV    EQU   $78C8         ; (8)
XR      EQU   $78D0         ; (4) raíz: x actual
YR      EQU   $78D4         ; (4)

        ORG   $1100
* ======================================================== arranque
ENTRADA JMP   INICIO
INICIO  LDS   #PILA
        CLR   COL
        LDD   MAGIC
        SUBD  #$B45C
        BEQ   TIBIO
        JSR   SNEW
        LDD   #$B45C
        STD   MAGIC
        LDX   #MBANNER
        JSR   PSTR
TIBIO   JMP   READY

* ======================================================== ciclo de comandos
READY   LDS   #PILA
        JSR   RESETS
        LDX   #0
        STX   CURL
        TST   COL
        BEQ   RD0
        JSR   NEWLN
RD0     LDX   #MOK
        JSR   PSTR
        JSR   NEWLN
RD1     LDS   #PILA
        LDX   #0
        STX   CURL
        LDX   #IBUF
        JSR   GETLN
        LDX   #IBUF
        STX   TXP
        JSR   PEEK
        TSTA
        BEQ   RD1
        CMPA  #'0'
        BCS   RD2
        CMPA  #'9'+1
        BCC   RD2
        JSR   EDITA                 ; línea numerada: editar el programa
        BRA   RD1
RD2     LDX   #TCMD                 ; RUN, LIST, NEW, BYE
        JSR   DISPATCH
        BCC   READY
        LDX   #IBUF                 ; modo directo
        STX   TXP
        JMP   EXEC

RESETS  LDX   #VSTK                 ; reinicia las pilas del intérprete
        STX   VSP
        LDX   #GSTK
        STX   GSP
        LDX   #FSTK
        STX   FSP
        CLR   STOPF
        CLR   JMPF
        RTS

* ======================================================== ejecución
EXEC    JSR   BRKCHK
        CLR   JMPF
        JSR   EXECST
        TST   STOPF
        BNE   EXFIN
        TST   JMPF
        BNE   EXEC
        JSR   PEEK
        CMPA  #':'
        BNE   EX2
        JSR   ADV
        BRA   EXEC
EX2     TSTA
        BEQ   EX3
        JMP   SNERR
EX3     LDX   CURL                  ; siguiente línea
        BEQ   EXFIN
        LDAB  2,X
        ABX
        STX   CURL
        LDD   0,X
        BEQ   EXFIN
        INX
        INX
        INX
        STX   TXP
        BRA   EXEC
EXFIN   JMP   READY

EXECST  JSR   PEEK                  ; ejecuta una instrucción
        TSTA
        BEQ   ES9
        CMPA  #':'
        BEQ   ES9
        CMPA  #'?'
        BNE   ES1
        JSR   ADV
        JMP   SPRINT
ES1     LDX   #TSTM
        JSR   DISPATCH
        BCC   ES9
        JMP   SLET                  ; asignación sin LET
ES9     RTS

BRKCHK  LDAA  SCSR                  ; Ctrl-C
        ANDA  #$20
        BEQ   BK9
        LDAA  SCDR
        CMPA  #3
        BNE   BK9
        LDX   #MBREAK
        JMP   ERROR
BK9     RTS

* ---- DISPATCH: X -> tabla [FDB rutina, FCC "PALABRA", 0]... FDB 0
*      si la palabra coincide ejecuta la rutina y regresa C=0; si no, C=1
DISPATCH STX  TBP
        LDD   0,X
        BEQ   DSNO
        INX
        INX
        JSR   MATCH
        BCC   DSSI
        LDX   TBP
        INX
        INX
DS2     LDAA  0,X
        INX
        TSTA
        BNE   DS2
        BRA   DISPATCH
DSSI    LDX   TBP
        LDX   0,X
        JSR   0,X
        CLC
        RTS
DSNO    SEC
        RTS

* ---- MATCH: X -> palabra (fin 0).  C=0 y avanza TXP si coincide
MATCH   STX   KWP
        JSR   PEEK
        STX   TP2
MT1     LDX   KWP
        LDAA  0,X
        BEQ   MTSI
        INX
        STX   KWP
        LDX   TP2
        CMPA  0,X
        BNE   MTNO
        INX
        STX   TP2
        BRA   MT1
MTSI    LDX   TP2
        STX   TXP
        CLC
        RTS
MTNO    SEC
        RTS

* ---- texto: PEEK (A = siguiente carácter no blanco), ADV (lo consume)
PEEK    LDX   TXP
PK1     LDAA  0,X
        CMPA  #$20
        BNE   PK2
        INX
        BRA   PK1
PK2     STX   TXP
        RTS
ADV     LDX   TXP
        INX
        STX   TXP
        RTS
ESPERA  PSHB                        ; exige el carácter B
        JSR   PEEK
        PULB
        CBA
        BEQ   ADV
        JMP   SNERR
FINST   JSR   PEEK                  ; A = 0 o ':' -> Z=1 (fin de instrucción)
        TSTA
        BEQ   FS9
        CMPA  #':'
FS9     RTS

* ======================================================== instrucciones
SREM    LDX   TXP                   ; REM: salta al fin de la línea
SR1     LDAA  0,X
        BEQ   SR9
        INX
        BRA   SR1
SR9     STX   TXP
        RTS

SEND    LDAA  #1                    ; END
        STAA  STOPF
        RTS

SSTOP   LDX   #MBREAK               ; STOP
        JMP   ERROR

SBYE    JMP   MONITOR

SNEW    LDX   #PROGINI              ; NEW
        STX   PEND
        CLR   0,X
        CLR   1,X
CLRVAR  LDX   #VARS                 ; borra variables numéricas y cadenas
CV1     CLR   0,X
        INX
        CPX   #SB1
        BNE   CV1
        RTS

SRUN    JSR   CLRVAR                ; RUN
        JSR   RESETS
        LDX   #PROGINI
        LDD   0,X
        BNE   RU1
        JMP   READY
RU1     STX   CURL
        INX
        INX
        INX
        STX   TXP
        JMP   EXEC

SLIST   LDX   #PROGINI              ; LIST
LS1     STX   LPTR
        LDD   0,X
        BEQ   LS9
        JSR   PRU16
        LDAA  #$20
        JSR   PUTC
        LDX   LPTR
        INX
        INX
        INX
        JSR   PSTR
        JSR   NEWLN
        JSR   BRKCHK
        LDX   LPTR
        LDAB  2,X
        ABX
        BRA   LS1
LS9     RTS

* ---- LET var = expresión  /  var$ = cadena
SLET    JSR   GETVAR
        BCC   SL0
        JMP   SNERR
SL0     STX   VADR
        TST   STRF
        BNE   SLS
        LDAB  #'='
        JSR   ESPERA
        LDX   VADR                  ; guarda la dirección (EXPR la usa)
        PSHX
        JSR   EXPR
        PULX
        JMP   STFAC
SLS     LDAB  #'='
        JSR   ESPERA
        LDX   VADR
        PSHX
        LDX   #SB1
        JSR   GETSTR
        PULX
        STX   DST                   ; copia SB1 -> variable (16 bytes)
        LDX   #SB1
        STX   SRC
        LDX   #16
        STX   CNTW
        JMP   MOVEDN

* ---- GOTO / GOSUB / RETURN
SGOTO   JSR   PARSELN
        BCC   GT1
        JMP   SNERR
GT1     JSR   FINDLN
        TST   EQLF
        BNE   GT2
        LDX   #MNOLIN
        JMP   ERROR
GT2     STX   CURL
        INX
        INX
        INX
        STX   TXP
        LDAA  #1
        STAA  JMPF
        RTS

SGOSUB  JSR   PARSELN
        BCC   GS1
        JMP   SNERR
GS1     STD   LNUM
        LDX   GSP
        CPX   #GSTKF
        BCS   GS2
        LDX   #MPILA
        JMP   ERROR
GS2     LDD   CURL
        STD   0,X
        LDD   TXP
        STD   2,X
        INX
        INX
        INX
        INX
        STX   GSP
        LDD   LNUM
        BRA   GT1

SRET    LDX   GSP
        CPX   #GSTK
        BNE   RT1
        LDX   #MRET
        JMP   ERROR
RT1     DEX
        DEX
        DEX
        DEX
        STX   GSP
        LDD   0,X
        STD   CURL
        LDD   2,X
        STD   TXP
        RTS                         ; continúa después del GOSUB

* ---- IF condición THEN línea | instrucción
SIF     JSR   EXPR
        LDX   #KTHEN
        JSR   MATCH
        BCC   IF1
        LDX   #KGOTO
        JSR   MATCH
        BCC   IF1
        JMP   SNERR
IF1     LDX   #FAC
        JSR   TST4
        BNE   IF2
        JMP   SREM                  ; falso: ignora el resto de la línea
IF2     JSR   PEEK
        CMPA  #'0'
        BCS   IF3
        CMPA  #'9'+1
        BCC   IF3
        JMP   SGOTO
IF3     JMP   EXECST

* ---- FOR var = a TO b [STEP c]   /   NEXT [var]
SFOR    JSR   GETVAR
        BCC   FR0
        JMP   SNERR
FR0     TST   STRF
        BEQ   FR1
        JMP   TMERR
FR1     STX   VADR
        LDAB  #'='
        JSR   ESPERA
        LDX   VADR
        PSHX
        JSR   EXPR
        PULX
        STX   VADR
        JSR   STFAC
        LDX   #KTO
        JSR   MATCH
        BCC   FR2
        JMP   SNERR
FR2     LDX   VADR
        PSHX
        JSR   EXPR
        LDX   #FLIM
        JSR   STFAC
        LDX   #FSTEP                ; STEP 1 por omisión
        JSR   CLR4
        LDAA  #100
        STAA  FSTEP+3
        LDX   #KSTEP
        JSR   MATCH
        BCS   FR3
        JSR   EXPR
        LDX   #FSTEP
        JSR   STFAC
FR3     PULX
        STX   VADR
        LDX   #FSTK                 ; si ya hay un FOR con esa variable, se quita
FR3A    CPX   FSP
        BCC   FR3C
        LDD   0,X
        SUBD  VADR
        BEQ   FR3B
        LDAB  #14
        ABX
        BRA   FR3A
FR3B    STX   FSP
FR3C    LDX   FSP
        CPX   #FSTKF
        BCS   FR4
        LDX   #MPILA
        JMP   ERROR
FR4     LDD   VADR
        STD   0,X
        LDD   FLIM
        STD   2,X
        LDD   FLIM+2
        STD   4,X
        LDD   FSTEP
        STD   6,X
        LDD   FSTEP+2
        STD   8,X
        LDD   CURL
        STD   10,X
        LDD   TXP
        STD   12,X
        LDAB  #14
        ABX
        STX   FSP
        RTS

SNEXT   LDX   FSP
        CPX   #FSTK
        BNE   NX1
NXERR   LDX   #MNEXT
        JMP   ERROR
NX1     LDAB  #14                   ; X -> marco superior
        NEGB
        LDAA  #$FF
        STX   T16
        ADDD  T16
        XGDX
        STX   POS
        JSR   PEEK                  ; NEXT con variable: busca su marco
        CMPA  #'A'
        BCS   NX2
        CMPA  #'Z'+1
        BCC   NX2
        JSR   GETVAR
        STX   T16
NXB     LDX   POS
        LDD   0,X
        SUBD  T16
        BEQ   NXM
        LDX   POS                   ; descarta ciclos internos sin NEXT
        CPX   #FSTK
        BNE   NXC
        JMP   NXERR
NXC     LDD   POS
        SUBD  #14
        STD   POS
        BRA   NXB
NXM     LDX   POS
        LDAB  #14
        ABX
        STX   FSP
NX2     LDX   POS
        LDD   0,X
        STD   VADR
        LDX   VADR                  ; var = var + paso
        JSR   LDARG
        LDX   POS
        LDAB  #6
        ABX
        JSR   LDFAC
        JSR   FADD
        LDX   VADR
        JSR   STFAC
        LDX   VADR                  ; compara con el límite
        JSR   LDARG
        LDX   POS
        INX
        INX
        JSR   LDFAC
        LDAA  #4                    ; <= si el paso es positivo
        LDX   POS
        TST   6,X
        BPL   NX3
        LDAA  #5                    ; >= si es negativo
NX3     JSR   FCMP
        LDX   #FAC
        JSR   TST4
        BEQ   NX4
        LDX   POS                   ; repite el ciclo
        LDD   10,X
        STD   CURL
        LDD   12,X
        STD   TXP
        RTS
NX4     LDX   POS                   ; termina: saca el marco
        STX   FSP
        RTS

* ---- PRINT
SPRINT  JSR   FINST
        BNE   PR1
        JMP   NEWLN
PR1     JSR   PEEK
        CMPA  #'"'
        BNE   PR3
        JSR   ADV
PR2     LDX   TXP
        LDAA  0,X
        BEQ   PRSEP
        INX
        STX   TXP
        CMPA  #'"'
        BEQ   PRSEP
        JSR   PUTC
        BRA   PR2
PR3     JSR   ESCADV                ; ¿variable de cadena?
        BCS   PR4
        JSR   GETVAR
        JSR   PSTR
        BRA   PRSEP
PR4     JSR   EXPR
        JSR   PRFIX
PRSEP   JSR   PEEK
        CMPA  #';'
        BNE   PS1
        JSR   ADV
        JSR   FINST
        BEQ   PS9
        BRA   PR1
PS1     CMPA  #','
        BNE   PS3
        JSR   ADV
PS2     LDAA  #$20                  ; tabula a la siguiente zona de 14
        JSR   PUTC
        LDAA  COL
PSZ     CMPA  #14
        BCS   PSZ2
        SUBA  #14
        BRA   PSZ
PSZ2    TSTA
        BNE   PS2
        JSR   FINST
        BEQ   PS9
        BRA   PR1
PS3     JSR   FINST
        BNE   PR1                   ; elementos juntos: como ';'
        JMP   NEWLN
PS9     RTS

* ---- ESCADV: C=0 si en TXP hay una variable de cadena (letra + '$')
ESCADV  JSR   PEEK
        CMPA  #'A'
        BCS   EC9
        CMPA  #'Z'+1
        BCC   EC9
        LDAA  1,X
        CMPA  #'$'
        BNE   EC9
        CLC
        RTS
EC9     SEC
        RTS

* ---- INPUT ["texto";] var [, var ...]
SINPUT  CLR   PRMF
        JSR   PEEK
        CMPA  #'"'
        BNE   IN2
        JSR   ADV
IN1     LDX   TXP
        LDAA  0,X
        BEQ   IN2
        INX
        STX   TXP
        CMPA  #'"'
        BEQ   IN1B
        JSR   PUTC
        BRA   IN1
IN1B    JSR   PEEK
        CMPA  #';'
        BEQ   IN1C
        CMPA  #','
        BEQ   IN1C
        JMP   SNERR
IN1C    JSR   ADV
        LDAA  #1
        STAA  PRMF
IN2     JSR   GETVAR
        BCC   IN3
        JMP   SNERR
IN3     STX   VADR
IN4     LDAA  #'?'                  ; pregunta
        JSR   PUTC
        LDAA  #$20
        JSR   PUTC
        LDX   #INBUF
        JSR   GETLN
        TST   STRF
        BEQ   IN6
        LDX   #INBUF                ; cadena: copia hasta 15 caracteres
        STX   SRC
        LDX   VADR
        STX   DST
        CLR   SLEN
IN5     LDX   SRC
        LDAA  0,X
        INX
        STX   SRC
        LDX   DST
        STAA  0,X
        BEQ   IN8
        INX
        STX   DST
        INC   SLEN
        LDAB  SLEN
        CMPB  #15
        BCS   IN5
        CLR   0,X
        BRA   IN8
IN6     LDD   TXP                   ; número
        STD   SVTXP
        LDX   #INBUF
        STX   TXP
        CLR   NEGI
        JSR   PEEK
        CMPA  #'-'
        BNE   IN6B
        INC   NEGI
        JSR   ADV
        JSR   PEEK
IN6B    CMPA  #'.'
        BEQ   IN6C
        CMPA  #'0'
        BCS   INREDO
        CMPA  #'9'+1
        BCC   INREDO
IN6C    JSR   NUMLIT
        JSR   PEEK
        TSTA
        BNE   INREDO
        TST   NEGI
        BEQ   IN7
        JSR   FNEG
IN7     LDD   SVTXP
        STD   TXP
        LDX   VADR
        JSR   STFAC
IN8     JSR   PEEK                  ; más variables
        CMPA  #','
        BNE   IN9
        JSR   ADV
        JMP   IN2
IN9     RTS
INREDO  LDD   SVTXP
        STD   TXP
        LDX   #MREDO
        JSR   PSTR
        JSR   NEWLN
        JMP   IN4

* ======================================================== editor de líneas
EDITA   JSR   PARSELN
        BCS   ED0
        SUBD  #0
        BNE   ED1
ED0     JMP   SNERR
ED1     STD   LNUM
        LDX   TXP                   ; un espacio después del número es opcional
        LDAA  0,X
        CMPA  #$20
        BNE   ED2
        INX
        STX   TXP
ED2     LDX   TXP                   ; longitud del texto (+1 del 0)
        STX   TS
        CLRB
ED3     LDAA  0,X
        BEQ   ED4
        INX
        INCB
        BRA   ED3
ED4     INCB
        STAB  TLEN
        LDD   LNUM
        JSR   FINDLN
        STX   POS
        TST   EQLF
        BEQ   ED5
        LDAB  2,X                   ; borra la línea existente
        CLRA
        STD   LPTR                  ; (longitud)
        ABX
        STX   SRC
        LDD   PEND
        ADDD  #2
        SUBD  SRC
        STD   CNTW
        LDX   POS
        STX   DST
        JSR   MOVEDN
        LDD   PEND
        SUBD  LPTR
        STD   PEND
ED5     LDAA  TLEN                  ; ¿línea vacía? (sólo borrar)
        CMPA  #1
        BNE   ED6
        RTS
ED6     ADDA  #3                    ; n = texto + 3
        TAB
        CLRA
        STD   T16
        ADDD  PEND
        ADDD  #1
        SUBD  #PROGTOP              ; ¿cabe?
        BCS   ED7
        LDX   #MLLENA
        JMP   ERROR
ED7     LDD   PEND                  ; abre espacio
        ADDD  #2
        SUBD  POS
        STD   CNTW
        LDD   PEND
        ADDD  #1
        STD   SRC
        ADDD  T16
        STD   DST
        JSR   MOVEUP
        LDD   PEND
        ADDD  T16
        STD   PEND
        LDX   POS                   ; encabezado y texto
        LDD   LNUM
        STD   0,X
        LDAA  T16+1
        STAA  2,X
        INX
        INX
        INX
        STX   DST
        LDX   TS
        STX   SRC
        LDAB  TLEN
        CLRA
        STD   CNTW
        JMP   MOVEDN

* ---- FINDLN: D = número -> X = primera línea >= número ; EQLF = 1 si igual
FINDLN  STD   LNUM2
        CLR   EQLF
        LDX   #PROGINI
FL1     LDD   0,X
        BEQ   FL9
        SUBD  LNUM2
        BCC   FL8
        LDAB  2,X
        ABX
        BRA   FL1
FL8     BNE   FL9
        INC   EQLF
FL9     RTS

* ---- PARSELN: número de línea en TXP -> D (C=1 si no hay)
PARSELN JSR   PEEK
        CLR   NDIG
        LDX   #0
        STX   LNUM2
PL1     LDX   TXP
        LDAA  0,X
        CMPA  #'0'
        BCS   PL9
        CMPA  #'9'+1
        BCC   PL9
        INX
        STX   TXP
        SUBA  #'0'
        STAA  TMPB
        LDD   LNUM2
        SUBD  #6554
        BCC   PLMAL
        LDD   LNUM2
        ASLD
        STD   T16
        ASLD
        ASLD
        ADDD  T16
        ADDB  TMPB
        ADCA  #0
        BCS   PLMAL
        STD   LNUM2
        INC   NDIG
        BRA   PL1
PL9     TST   NDIG
        BEQ   PLNO
        LDD   LNUM2
        CLC
        RTS
PLNO    SEC
        RTS
PLMAL   JMP   SNERR

* ---- MOVEDN / MOVEUP: copia CNTW bytes de SRC a DST (hacia arriba / atrás)
MOVEDN  LDX   CNTW
        BEQ   MD9
        DEX
        STX   CNTW
        LDX   SRC
        LDAA  0,X
        INX
        STX   SRC
        LDX   DST
        STAA  0,X
        INX
        STX   DST
        BRA   MOVEDN
MD9     RTS
MOVEUP  LDX   CNTW
        BEQ   MU9
        DEX
        STX   CNTW
        LDX   SRC
        LDAA  0,X
        DEX
        STX   SRC
        LDX   DST
        STAA  0,X
        DEX
        STX   DST
        BRA   MOVEUP
MU9     RTS

* ======================================================== variables y cadenas
* ---- GETVAR: lee letra [dígito] [$] -> X = dirección, STRF = 1 si cadena
GETVAR  JSR   PEEK
        CMPA  #'A'
        BCS   GVNO
        CMPA  #'Z'+1
        BCC   GVNO
        SUBA  #'A'
        STAA  VLET
        JSR   ADV
        LDAA  0,X
        CMPA  #'$'
        BEQ   GVSTR
        CLR   VSUB
        CMPA  #'0'
        BCS   GV1
        CMPA  #'9'+1
        BCC   GV1
        SUBA  #'0'-1
        STAA  VSUB
        INX
        STX   TXP
GV1     LDAA  VLET
        LDAB  #11
        MUL
        ADDB  VSUB
        ADCA  #0
        ASLD
        ASLD
        ADDD  #VARS
        XGDX
        CLR   STRF
        CLC
        RTS
GVSTR   INX
        STX   TXP
        LDAA  VLET
        LDAB  #16
        MUL
        ADDD  #SVARS
        XGDX
        LDAA  #1
        STAA  STRF
        CLC
        RTS
GVNO    SEC
        RTS

* ---- GETSTR: cadena ("texto" o A$) -> buffer X (máx. 15 caracteres)
GETSTR  STX   SDST
        CLR   SLEN
        JSR   PEEK
        CMPA  #'"'
        BNE   GSV
        JSR   ADV
GSL     LDX   TXP
        LDAA  0,X
        BEQ   GSFIN
        INX
        STX   TXP
        CMPA  #'"'
        BEQ   GSFIN
        JSR   SPUT
        BRA   GSL
GSV     JSR   GETVAR
        BCC   GSV1
        JMP   SNERR
GSV1    TST   STRF
        BNE   GSV2
        JMP   TMERR
GSV2    STX   SSRC
GSV3    LDX   SSRC
        LDAA  0,X
        BEQ   GSFIN
        INX
        STX   SSRC
        JSR   SPUT
        BRA   GSV3
GSFIN   LDX   SDST
        CLR   0,X
        RTS
SPUT    LDAB  SLEN
        CMPB  #15
        BCC   SP9
        LDX   SDST
        STAA  0,X
        INX
        STX   SDST
        INC   SLEN
SP9     RTS

* ======================================================== expresiones
* EXPR -> FAC.  Relacionales dan 1 (verdadero) o 0 (falso)
EXPR    JSR   PEEK
        CMPA  #'"'
        BEQ   EXSTR
        JSR   ESCADV
        BCC   EXSTR
        JSR   SUMA
        JSR   RELOP
        TSTA
        BEQ   EXP9
        PSHA
        JSR   VPUSH
        JSR   SUMA
        JSR   VPOP
        PULA
        JMP   FCMP
EXP9    RTS
EXSTR   LDX   #SB1                  ; comparación de cadenas (= o <>)
        JSR   GETSTR
        JSR   RELOP
        CMPA  #1
        BEQ   ES2
        CMPA  #6
        BEQ   ES2
        JMP   TMERR
ES2     STAA  RELC
        LDX   #SB2
        JSR   GETSTR
        LDX   #SB1
ESC1    LDAA  0,X
        CMPA  16,X
        BNE   ESNE
        TSTA
        BEQ   ESEQ
        INX
        BRA   ESC1
ESEQ    LDAA  #1
        BRA   ESR
ESNE    CLRA
ESR     LDAB  RELC
        CMPB  #6
        BNE   ESR2
        EORA  #1
ESR2    JMP   FBOOL

RELOP   JSR   PEEK
        CMPA  #'='
        BNE   RO1
        JSR   ADV
        LDAA  #1
        RTS
RO1     CMPA  #'<'
        BNE   RO3
        JSR   ADV
        LDAA  0,X
        CMPA  #'='
        BNE   RO2
        JSR   ADV
        LDAA  #4
        RTS
RO2     CMPA  #'>'
        BNE   RO2B
        JSR   ADV
        LDAA  #6
        RTS
RO2B    LDAA  #2
        RTS
RO3     CMPA  #'>'
        BNE   RO9
        JSR   ADV
        LDAA  0,X
        CMPA  #'='
        BNE   RO3B
        JSR   ADV
        LDAA  #5
        RTS
RO3B    LDAA  #3
        RTS
RO9     CLRA
        RTS

SUMA    JSR   TERM
SM1     JSR   PEEK
        CMPA  #'+'
        BEQ   SM2
        CMPA  #'-'
        BEQ   SM2
        RTS
SM2     PSHA
        JSR   ADV
        JSR   VPUSH
        JSR   TERM
        JSR   VPOP
        PULA
        CMPA  #'+'
        BEQ   SM3
        JSR   FSUB
        BRA   SM1
SM3     JSR   FADD
        BRA   SM1

TERM    JSR   UNARIO
TM1     JSR   PEEK
        CMPA  #'*'
        BEQ   TM2
        CMPA  #'/'
        BEQ   TM2
        RTS
TM2     PSHA
        JSR   ADV
        JSR   VPUSH
        JSR   UNARIO
        JSR   VPOP
        PULA
        CMPA  #'*'
        BEQ   TM3
        JSR   FDIV
        BRA   TM1
TM3     JSR   FMUL
        BRA   TM1

UNARIO  JSR   PEEK
        CMPA  #'-'
        BNE   UN1
        JSR   ADV
        JSR   UNARIO
        JMP   FNEG
UN1     CMPA  #'+'
        BNE   POT
        JSR   ADV
        BRA   UNARIO

POT     JSR   PRIMARIO
        JSR   PEEK
        CMPA  #'^'
        BNE   PT9
        JSR   ADV
        JSR   VPUSH
        JSR   UNARIO
        JSR   VPOP
        JMP   FPOW
PT9     RTS

PRIMARIO JSR  PEEK
        CMPA  #'('
        BNE   PM1
        JSR   ADV
        JSR   EXPR
        LDAB  #')'
        JMP   ESPERA
PM1     CMPA  #'.'
        BEQ   PM2
        CMPA  #'0'
        BCS   PM3
        CMPA  #'9'+1
        BCC   PM3
PM2     JMP   NUMLIT
PM3     LDX   #TFUN
        JSR   DISPATCH
        BCC   PM9
        JSR   GETVAR
        BCC   PM4
        JMP   SNERR
PM4     TST   STRF
        BEQ   PM5
        JMP   TMERR
PM5     JMP   LDFAC
PM9     RTS

* ---- funciones:  nombre( expr )
ARGFUN  LDAB  #'('
        JSR   ESPERA
        JSR   EXPR
        LDAB  #')'
        JMP   ESPERA

FABS    JSR   ARGFUN
        TST   FAC
        BPL   FA9
        JMP   FNEG
FA9     RTS

FINT    JSR   ARGFUN                ; INT: mayor entero <= x
        LDX   #FAC
        JSR   COPNUM
        CLR   SGNF
        TST   NUM
        BPL   FI1
        INC   SGNF
        LDX   #NUM
        JSR   NEG4
FI1     LDD   #100
        STD   DEN
        JSR   DIV32
        LDX   #NUM                  ; NUM = parte entera * 100
        JSR   MUL10
        JSR   MUL10
        TST   SGNF
        BEQ   FI3
        LDX   #NUM
        JSR   NEG4
        LDD   REM
        BEQ   FI3
        LDX   #NUM                  ; negativo con fracción: resta 1
        LDAA  NUM+3
        SUBA  #100
        STAA  NUM+3
        LDAA  NUM+2
        SBCA  #0
        STAA  NUM+2
        LDAA  NUM+1
        SBCA  #0
        STAA  NUM+1
        LDAA  NUM
        SBCA  #0
        STAA  NUM
FI3     LDX   #NUM
        JMP   LDFAC

FSQR    JSR   ARGFUN                ; SQR: raíz(x*100) por Newton
        TST   FAC
        BPL   FQ1
        LDX   #MILEG
        JMP   ERROR
FQ1     LDX   #FAC
        JSR   TST4
        BNE   FQ2
        RTS
FQ2     LDX   #FAC                  ; NSAV = FAC * 100  (64 bits)
        JSR   COPMC
        LDX   #MP100
        JSR   UMUL32
        LDX   #DVD
        LDAB  #8
        STX   SRC
        LDX   #NSAV
        STX   DST
        CLRA
        STD   CNTW
        JSR   MOVEDN
        LDX   #XR                   ; x = 2^20
        JSR   CLR4
        LDAA  #$10
        STAA  XR+1
FQ3     LDX   #NSAV                 ; q = n / x
        STX   SRC
        LDX   #DVD
        STX   DST
        LDX   #8
        STX   CNTW
        JSR   MOVEDN
        LDD   XR
        STD   DVS
        LDD   XR+2
        STD   DVS+2
        JSR   UDIV64
        LDAA  DVD+7                 ; y = (x + q) / 2
        ADDA  XR+3
        STAA  YR+3
        LDAA  DVD+6
        ADCA  XR+2
        STAA  YR+2
        LDAA  DVD+5
        ADCA  XR+1
        STAA  YR+1
        LDAA  DVD+4
        ADCA  XR
        STAA  YR
        LDX   #YR
        JSR   LSR4
        LDAA  YR+3                  ; si y >= x terminó
        SUBA  XR+3
        LDAA  YR+2
        SBCA  XR+2
        LDAA  YR+1
        SBCA  XR+1
        LDAA  YR
        SBCA  XR
        BCC   FQ4
        LDD   YR
        STD   XR
        LDD   YR+2
        STD   XR+2
        BRA   FQ3
FQ4     LDX   #XR
        JMP   LDFAC

* ======================================================== aritmética
* FAC <- ARG op FAC   (ARG = operando izquierdo)
FADD    LDAA  ARG+3
        ADDA  FAC+3
        STAA  FAC+3
        LDAA  ARG+2
        ADCA  FAC+2
        STAA  FAC+2
        LDAA  ARG+1
        ADCA  FAC+1
        STAA  FAC+1
        LDAA  ARG
        ADCA  FAC
        STAA  FAC
        BVS   OVERR
        RTS
FSUB    LDAA  ARG+3
        SUBA  FAC+3
        STAA  FAC+3
        LDAA  ARG+2
        SBCA  FAC+2
        STAA  FAC+2
        LDAA  ARG+1
        SBCA  FAC+1
        STAA  FAC+1
        LDAA  ARG
        SBCA  FAC
        STAA  FAC
        BVS   OVERR
        RTS
OVERR   LDX   #MOVER
        JMP   ERROR

FNEG    LDX   #FAC
NEG4    COM   0,X
        COM   1,X
        COM   2,X
        COM   3,X
        INC   3,X
        BNE   NG9
        INC   2,X
        BNE   NG9
        INC   1,X
        BNE   NG9
        INC   0,X
NG9     RTS

* ---- signos: deja |ARG| y |FAC| y SGNF = signo del resultado
SIGNOS  CLR   SGNF
        TST   ARG
        BPL   SG1
        INC   SGNF
        LDX   #ARG
        JSR   NEG4
SG1     TST   FAC
        BPL   SG2
        LDAA  SGNF
        EORA  #1
        STAA  SGNF
        JSR   FNEG
SG2     RTS

* ---- resultado de 64 bits en DVD -> FAC (con signo); error si no cabe
RES64   LDAA  DVD
        ORAA  DVD+1
        ORAA  DVD+2
        ORAA  DVD+3
        BNE   OVERR
        TST   DVD+4
        BMI   OVERR
        LDD   DVD+4
        STD   FAC
        LDD   DVD+6
        STD   FAC+2
        TST   SGNF
        BEQ   RS9
        JMP   FNEG
RS9     RTS

* ---- suma D (16 bits) a DVD (64 bits)
ADDDVD  ADDD  DVD+6
        STD   DVD+6
        LDX   #DVD+5
        LDAB  #6
AD1     LDAA  0,X
        ADCA  #0
        STAA  0,X
        DEX
        DECB
        BNE   AD1
        RTS

FMUL    JSR   SIGNOS                ; FAC = (ARG * FAC + 50) / 100
        LDX   #ARG
        JSR   COPMC
        LDX   #FAC
        JSR   UMUL32
        LDD   #50
        JSR   ADDDVD
        LDX   #DVS
        JSR   CLR4
        LDAA  #100
        STAA  DVS+3
        JSR   UDIV64
        JMP   RES64

FDIV    LDX   #FAC                  ; FAC = (ARG * 100 + |FAC|/2) / FAC
        JSR   TST4
        BNE   FD1
        LDX   #MDIV0
        JMP   ERROR
FD1     JSR   SIGNOS
        LDD   FAC
        STD   DVS
        LDD   FAC+2
        STD   DVS+2
        LDX   #ARG
        JSR   COPMC
        LDX   #MP100
        JSR   UMUL32
        LDD   DVS+2                 ; redondeo: + divisor/2 (divisor < 2^31)
        STD   T4+2
        LDD   DVS
        STD   T4
        LDX   #T4
        JSR   LSR4
        LDAA  DVD+7
        ADDA  T4+3
        STAA  DVD+7
        LDAA  DVD+6
        ADCA  T4+2
        STAA  DVD+6
        LDAA  DVD+5
        ADCA  T4+1
        STAA  DVD+5
        LDAA  DVD+4
        ADCA  T4
        STAA  DVD+4
        LDD   #0
        JSR   ADDDVD4
        JSR   UDIV64
        JMP   RES64
ADDDVD4 LDAA  DVD+3                 ; propaga el acarreo a la parte alta
        ADCA  #0
        STAA  DVD+3
        LDAA  DVD+2
        ADCA  #0
        STAA  DVD+2
        LDAA  DVD+1
        ADCA  #0
        STAA  DVD+1
        LDAA  DVD
        ADCA  #0
        STAA  DVD
        RTS

* ---- FPOW: FAC = ARG ^ INT(FAC)
FPOW    LDX   #FAC
        JSR   COPNUM
        CLR   SGNF
        TST   NUM
        BPL   PW1
        INC   SGNF
        LDX   #NUM
        JSR   NEG4
PW1     LDD   #100
        STD   DEN
        JSR   DIV32
        LDD   NUM                   ; exponente <= 255
        BNE   PWERR
        LDAA  NUM+2
        BNE   PWERR
        LDAA  NUM+3
        STAA  NPOW
        LDAA  SGNF
        STAA  RPOW
        LDD   ARG
        STD   BASEV
        LDD   ARG+2
        STD   BASEV+2
        LDX   #FAC                  ; FAC = 1
        JSR   CLR4
        LDAA  #100
        STAA  FAC+3
PW2     TST   NPOW
        BEQ   PW3
        LDD   BASEV
        STD   ARG
        LDD   BASEV+2
        STD   ARG+2
        JSR   FMUL
        DEC   NPOW
        BRA   PW2
PW3     TST   RPOW
        BEQ   PW9
        LDD   FAC                   ; exponente negativo: 1 / x
        STD   T4
        LDD   FAC+2
        STD   T4+2
        LDX   #ARG
        JSR   CLR4
        LDAA  #100
        STAA  ARG+3
        LDX   #T4
        JSR   LDFAC
        JMP   FDIV
PW9     RTS
PWERR   LDX   #MILEG
        JMP   ERROR

* ---- FCMP: compara ARG con FAC según A (1 = 2 < 3 > 4 <= 5 >= 6 <>) -> FAC 1/0
FCMP    STAA  RELC
        CLR   LTF
        CLR   EQF
        LDAA  ARG+3
        SUBA  FAC+3
        STAA  T4+3
        LDAA  ARG+2
        SBCA  FAC+2
        STAA  T4+2
        LDAA  ARG+1
        SBCA  FAC+1
        STAA  T4+1
        LDAA  ARG
        SBCA  FAC
        STAA  T4
        BGE   CP1
        INC   LTF
CP1     LDX   #T4
        JSR   TST4
        BNE   CP2
        INC   EQF
CP2     LDAB  RELC
        LDAA  EQF                   ; 1  =
        CMPB  #1
        BEQ   FBOOL
        LDAA  LTF                   ; 2  <
        CMPB  #2
        BEQ   FBOOL
        LDAA  LTF                   ; 3  >   = no(< o =)
        ORAA  EQF
        EORA  #1
        CMPB  #3
        BEQ   FBOOL
        LDAA  LTF                   ; 4  <=
        ORAA  EQF
        CMPB  #4
        BEQ   FBOOL
        LDAA  LTF                   ; 5  >=
        EORA  #1
        CMPB  #5
        BEQ   FBOOL
        LDAA  EQF                   ; 6  <>
        EORA  #1
FBOOL   PSHA                        ; FAC = A (0 o 1) en centésimas
        LDX   #FAC
        JSR   CLR4
        PULA
        TSTA
        BEQ   FB9
        LDAA  #100
        STAA  FAC+3
FB9     RTS

* ---- números literales: TXP -> FAC (centésimas)
NUMLIT  LDX   #FAC
        JSR   CLR4
        CLR   NDEC
        CLR   DOTF
NL1     LDX   TXP
        LDAA  0,X
        CMPA  #'.'
        BNE   NL2
        TST   DOTF
        BNE   NL5
        INC   DOTF
        INX
        STX   TXP
        BRA   NL1
NL2     CMPA  #'0'
        BCS   NL5
        CMPA  #'9'+1
        BCC   NL5
        INX
        STX   TXP
        TST   DOTF
        BEQ   NL3
        LDAB  NDEC
        CMPB  #2
        BCC   NL1                   ; más de 2 decimales: se ignoran
        INC   NDEC
NL3     SUBA  #'0'
        STAA  TMPB
        LDAA  FAC
        CMPA  #$0C
        BCC   NLOV
        LDX   #FAC
        JSR   MUL10
        LDAB  TMPB
        CLRA
        ADDD  FAC+2
        STD   FAC+2
        LDAA  FAC+1
        ADCA  #0
        STAA  FAC+1
        LDAA  FAC
        ADCA  #0
        STAA  FAC
        BRA   NL1
NL5     LDAA  NDEC                  ; completa a 2 decimales
NL6     CMPA  #2
        BCC   NL9
        PSHA
        LDX   #FAC
        JSR   MUL10
        PULA
        INCA
        BRA   NL6
NL9     RTS
NLOV    JMP   OVERR

* ======================================================== impresión
PUTC    JSR   OUTCH
        CMPA  #$20
        BCS   PC9
        INC   COL
PC9     RTS
NEWLN   LDAA  #$0D
        JSR   OUTCH
        LDAA  #$0A
        JSR   OUTCH
        CLR   COL
        RTS
PSTR    LDAA  0,X
        BEQ   PS0
        JSR   PUTC
        INX
        BRA   PSTR
PS0     RTS

* ---- PRFIX: imprime FAC:  " 12.5 "  "-3 "
PRFIX   LDX   #FAC
        JSR   COPNUM
        LDAA  #$20
        TST   NUM
        BPL   PF1
        LDX   #NUM
        JSR   NEG4
        LDAA  #'-'
PF1     JSR   PUTC
        LDD   #100
        STD   DEN
        JSR   DIV32
        LDAA  REM+1
        STAA  FRAC
        JSR   PRNUM
        LDAA  FRAC
        BEQ   PF3
        LDAA  #'.'
        JSR   PUTC
        LDAA  FRAC
        LDAB  #'0'
PF2     CMPA  #10
        BCS   PF2B
        SUBA  #10
        INCB
        BRA   PF2
PF2B    PSHA
        TBA
        JSR   PUTC
        PULA
        TSTA
        BEQ   PF3
        ADDA  #'0'
        JSR   PUTC
PF3     LDAA  #$20
        JMP   PUTC

* ---- PRNUM: NUM sin signo en decimal
PRNUM   LDD   #10
        STD   DEN
        CLR   NDIG
PN1     JSR   DIV32
        LDAA  REM+1
        LDAB  NDIG
        LDX   #DIG
        ABX
        STAA  0,X
        INC   NDIG
        LDX   #NUM
        JSR   TST4
        BNE   PN1
PN2     DEC   NDIG
        LDAB  NDIG
        LDX   #DIG
        ABX
        LDAA  0,X
        ADDA  #'0'
        JSR   PUTC
        TST   NDIG
        BNE   PN2
        RTS

* ---- PRU16: D sin signo en decimal (usa IDIV)
PRU16   CLR   NDIG
PU1     LDX   #10
        IDIV
        STX   QT
        LDX   #DIG
        PSHB
        LDAB  NDIG
        ABX
        PULB
        STAB  0,X
        INC   NDIG
        LDD   QT
        BNE   PU1
        BRA   PN2

* ======================================================== rutinas de 32/64 bits
CLR4    CLR   0,X
        CLR   1,X
        CLR   2,X
        CLR   3,X
        RTS
TST4    LDAA  0,X                   ; Z = 1 si (X) = 0
        ORAA  1,X
        ORAA  2,X
        ORAA  3,X
        RTS
LSR4    LSR   0,X
        ROR   1,X
        ROR   2,X
        ROR   3,X
        RTS
LDFAC   LDD   0,X                   ; FAC <- (X)
        STD   FAC
        LDD   2,X
        STD   FAC+2
        RTS
LDARG   LDD   0,X                   ; ARG <- (X)
        STD   ARG
        LDD   2,X
        STD   ARG+2
        RTS
STFAC   LDD   FAC                   ; (X) <- FAC
        STD   0,X
        LDD   FAC+2
        STD   2,X
        RTS
COPNUM  LDD   0,X                   ; NUM <- (X)
        STD   NUM
        LDD   2,X
        STD   NUM+2
        RTS
COPMC   LDD   0,X                   ; MC <- (X)
        STD   MC
        LDD   2,X
        STD   MC+2
        RTS
MUL10   PSHX                        ; (X) <- (X) * 10
        LDD   2,X
        STD   T4+2
        LDD   0,X
        STD   T4
        JSR   ASL4
        JSR   ASL4
        LDAA  3,X
        ADDA  T4+3
        STAA  3,X
        LDAA  2,X
        ADCA  T4+2
        STAA  2,X
        LDAA  1,X
        ADCA  T4+1
        STAA  1,X
        LDAA  0,X
        ADCA  T4
        STAA  0,X
        JSR   ASL4
        PULX
        RTS
ASL4    ASL   3,X
        ROL   2,X
        ROL   1,X
        ROL   0,X
        RTS

VPUSH   LDX   VSP                   ; pila de valores <- FAC
        CPX   #VSTKF
        BCS   VP1
        LDX   #MPILA
        JMP   ERROR
VP1     LDD   FAC
        STD   0,X
        LDD   FAC+2
        STD   2,X
        INX
        INX
        INX
        INX
        STX   VSP
        RTS
VPOP    LDX   VSP                   ; ARG <- pila de valores
        DEX
        DEX
        DEX
        DEX
        STX   VSP
        JMP   LDARG

* ---- DIV32: NUM <- NUM / DEN (16 bits), REM <- residuo
DIV32   LDX   #0
        STX   REM
        LDAA  #32
        STAA  CNT
DV1     LDX   #NUM
        JSR   ASL4
        ROL   REM+1
        ROL   REM
        LDAB  REM+1
        SUBB  DEN+1
        LDAA  REM
        SBCA  DEN
        BCS   DV2
        STAA  REM
        STAB  REM+1
        INC   NUM+3
DV2     DEC   CNT
        BNE   DV1
        RTS

* ---- UMUL32: DVD (64) <- MC * (X)  (32 x 32 bits sin signo)
UMUL32  LDD   0,X
        STD   DVD+4
        LDD   2,X
        STD   DVD+6
        LDX   #DVD
        JSR   CLR4
        LDAA  #32
        STAA  CNT
UM1     LDAA  DVD+7
        LSRA
        BCC   UM2
        LDAA  DVD+3
        ADDA  MC+3
        STAA  DVD+3
        LDAA  DVD+2
        ADCA  MC+2
        STAA  DVD+2
        LDAA  DVD+1
        ADCA  MC+1
        STAA  DVD+1
        LDAA  DVD
        ADCA  MC
        STAA  DVD
UM2     LDX   #DVD
        LDAB  #8
UM3     ROR   0,X
        INX
        DECB
        BNE   UM3
        DEC   CNT
        BNE   UM1
        RTS

* ---- UDIV64: DVD (64) <- DVD / DVS (32), REMD <- residuo
UDIV64  LDX   #REMD
        JSR   CLR4
        LDAA  #64
        STAA  CNT
UD1     LDX   #DVD+7
        LDAB  #12
        CLC
UD2     ROL   0,X
        DEX
        DECB
        BNE   UD2
        LDAA  REMD+3
        SUBA  DVS+3
        STAA  TRY+3
        LDAA  REMD+2
        SBCA  DVS+2
        STAA  TRY+2
        LDAA  REMD+1
        SBCA  DVS+1
        STAA  TRY+1
        LDAA  REMD
        SBCA  DVS
        STAA  TRY
        BCS   UD3
        LDD   TRY
        STD   REMD
        LDD   TRY+2
        STD   REMD+2
        INC   DVD+7
UD3     DEC   CNT
        BNE   UD1
        RTS

* ======================================================== entrada de línea
GETLN   STX   GLP                   ; X -> buffer; eco, retroceso, mayúsculas
        CLR   GLN
        CLR   QUOTF
GL1     JSR   INCH
        CMPA  #$0D
        BNE   *+5
        JMP   GLFIN
        CMPA  #$0A
        BEQ   GL1
        CMPA  #$03                  ; Ctrl-C: línea vacía
        BNE   GL2
        LDX   GLP
        CLR   0,X
        JSR   NEWLN
        JMP   READY
GL2     CMPA  #$08
        BEQ   GLBS
        CMPA  #$7F
        BEQ   GLBS
        CMPA  #$20
        BCS   GL1
        LDAB  GLN
        CMPB  #80
        BCC   GL1
        CMPA  #'"'
        BNE   GL3
        LDAB  QUOTF
        EORB  #1
        STAB  QUOTF
GL3     TST   QUOTF
        BNE   GL4
        CMPA  #'a'
        BCS   GL4
        CMPA  #'z'+1
        BCC   GL4
        SUBA  #$20
GL4     LDX   GLP
        STAA  0,X
        INX
        STX   GLP
        INC   GLN
        JSR   OUTCH
        BRA   GL1
GLBS    TST   GLN
        BEQ   GL1
        LDX   GLP
        DEX
        STX   GLP
        DEC   GLN
        LDAA  0,X
        CMPA  #'"'
        BNE   GLB2
        LDAB  QUOTF
        EORB  #1
        STAB  QUOTF
GLB2    LDAA  #$08
        JSR   OUTCH
        LDAA  #$20
        JSR   OUTCH
        LDAA  #$08
        JSR   OUTCH
        JMP   GL1
GLFIN   LDX   GLP
        CLR   0,X
        JMP   NEWLN

* ======================================================== errores
SNERR   LDX   #MSN
        BRA   ERROR
TMERR   LDX   #MTIPO
ERROR   STX   ERRM
        TST   COL
        BEQ   ER0
        JSR   NEWLN
ER0     LDAA  #'?'
        JSR   PUTC
        LDX   ERRM
        JSR   PSTR
        LDX   CURL
        BEQ   ER1
        LDX   #MEN
        JSR   PSTR
        LDX   CURL
        LDD   0,X
        JSR   PRU16
ER1     JSR   NEWLN
        JMP   READY

* ======================================================== tablas y textos
TCMD    FDB   SRUN
        FCC   "RUN"
        FCB   0
        FDB   SLIST
        FCC   "LIST"
        FCB   0
        FDB   SNEW
        FCC   "NEW"
        FCB   0
        FDB   SBYE
        FCC   "BYE"
        FCB   0
        FDB   0
TSTM    FDB   SPRINT
        FCC   "PRINT"
        FCB   0
        FDB   SINPUT
        FCC   "INPUT"
        FCB   0
        FDB   SLET
        FCC   "LET"
        FCB   0
        FDB   SIF
        FCC   "IF"
        FCB   0
        FDB   SGOTO
        FCC   "GOTO"
        FCB   0
        FDB   SGOSUB
        FCC   "GOSUB"
        FCB   0
        FDB   SRET
        FCC   "RETURN"
        FCB   0
        FDB   SFOR
        FCC   "FOR"
        FCB   0
        FDB   SNEXT
        FCC   "NEXT"
        FCB   0
        FDB   SEND
        FCC   "END"
        FCB   0
        FDB   SSTOP
        FCC   "STOP"
        FCB   0
        FDB   SREM
        FCC   "REM"
        FCB   0
        FDB   0
TFUN    FDB   FSQR
        FCC   "SQR"
        FCB   0
        FDB   FABS
        FCC   "ABS"
        FCB   0
        FDB   FINT
        FCC   "INT"
        FCB   0
        FDB   0
KTHEN   FCC   "THEN"
        FCB   0
KGOTO   FCC   "GOTO"
        FCB   0
KTO     FCC   "TO"
        FCB   0
KSTEP   FCC   "STEP"
        FCB   0
MP100   FCB   0,0,0,100
MBANNER FCB   $0D,$0A
        FCC   "HC11 BASIC - AMIBA 7   (numeros con 2 decimales)"
        FCB   $0D,$0A
        FCC   "RUN LIST NEW BYE   Ctrl-C detiene"
        FCB   $0D,$0A,0
MOK     FCC   "OK"
        FCB   0
MSN     FCC   "ERROR DE SINTAXIS"
        FCB   0
MTIPO   FCC   "TIPO INCORRECTO"
        FCB   0
MNOLIN  FCC   "LINEA INEXISTENTE"
        FCB   0
MRET    FCC   "RETURN SIN GOSUB"
        FCB   0
MNEXT   FCC   "NEXT SIN FOR"
        FCB   0
MPILA   FCC   "PILA LLENA"
        FCB   0
MLLENA  FCC   "MEMORIA LLENA"
        FCB   0
MOVER   FCC   "DESBORDAMIENTO"
        FCB   0
MDIV0   FCC   "DIVISION ENTRE CERO"
        FCB   0
MILEG   FCC   "VALOR ILEGAL"
        FCB   0
MBREAK  FCC   "INTERRUMPIDO"
        FCB   0
MREDO   FCC   "?REPITA"
        FCB   0
MEN     FCC   " EN "
        FCB   0
PROGINI FDB   0                     ; aquí empieza el programa BASIC
