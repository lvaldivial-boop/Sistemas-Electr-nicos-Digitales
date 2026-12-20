* ==========================================================================
*  cuadratica.asm  -  Solución de  A*X^2 + B*X + C = 0  "como en BASIC"
*                     (traducción de cuadratica.bas) para cargar con el monitor
*
*   1. python3 ensamblador.py ../programas/cuadratica.asm
*   2. PuTTY:  L  + pegar cuadratica.s19      3. PuTTY:  G 0100
*
*  Pide A, B y C (enteros de -127 a 127, como INPUT), calcula el
*  discriminante y las raíces reales, la raíz doble o las complejas, con 2
*  decimales (redondeadas).  Las raíces también aparecen en el LCD.
*  Al final pregunta "OTRA ECUACION (S/N)?"; con N regresa al monitor (RTS).
*
*  El procesador no tiene punto flotante ni división: se usa aritmética
*  entera de 32 bits y las raíces se calculan en centésimas:
*      100*x = ( -100*B  +/-  RAIZ(D*10000) ) / (2*A)
*  RAIZ es la raíz cuadrada entera (método bit a bit) y la división es por
*  corrimiento y resta, ambas hechas con instrucciones de 8 bits.
* ==========================================================================
OUTCH   EQU   $0A03         ; rutinas del monitor
INCH    EQU   $0A06
CRLF    EQU   $0A0F
LCDCMD  EQU   $0A12
LCDCHR  EQU   $0A15

* ---- variables
COEFA   EQU   $0800
COEFB   EQU   $0801
COEFC   EQU   $0802
SGN     EQU   $0803
LCDF    EQU   $0804         ; 1 = la salida también va al LCD
CNT     EQU   $0805
NEGF    EQU   $0806
VAL     EQU   $0807
NDIG    EQU   $0808
TMP8    EQU   $0809
SGNA    EQU   $080A
SGND    EQU   $080B
ERRF    EQU   $080C
FRAC    EQU   $080D
PPTR    EQU   $080E         ; 2
DEN     EQU   $0810         ; 2  divisor
DENS    EQU   $0812         ; 2
REM     EQU   $0814         ; 2  residuo
OPB     EQU   $0818         ; 4  segundo operando de 32 bits
D32     EQU   $081C         ; 4  discriminante
RES     EQU   $0820         ; 4  raíz
OP      EQU   $0824         ; 4
ONE     EQU   $0828         ; 4
TMP     EQU   $082C         ; 4
NUM     EQU   $0830         ; 4  numerador / cociente
P32     EQU   $0834         ; 4  -100*B
S32     EQU   $0838         ; 4  RAIZ(|D|*10000)
DIG     EQU   $0840         ; 12 dígitos decimales

        ORG   $0100
* ======================================================== programa principal
INICIO  CLR   LCDF
        LDX   #MTIT                 ; 40 PRINT "SOLUCION ..."
        JSR   PSTR
OTRA    CLR   LCDF
        LDX   #MA                   ; 50 INPUT "A";A
        JSR   INNUM
        STAA  COEFA
        LDX   #MB                   ; 60 INPUT "B";B
        JSR   INNUM
        STAA  COEFB
        LDX   #MC                   ; 70 INPUT "C";C
        JSR   INNUM
        STAA  COEFC
        JSR   RESUELVE
        CLR   LCDF
        LDX   #MOTRA                ; 400 INPUT "OTRA ECUACION (S/N)";R$
        JSR   PSTR
OTR1    JSR   INCH
        CMPA  #$0D                  ; ignora Enter / salto de línea
        BEQ   OTR1
        CMPA  #$0A
        BEQ   OTR1
        JSR   PUTC
        PSHA
        JSR   CRLF
        PULA
        ANDA  #$DF                  ; a mayúscula
        CMPA  #'S'                  ; 410 IF R$="S" THEN 50
        BEQ   OTRA
        RTS                         ; 420 END (regresa al monitor)

* ======================================================== resolver
RESUELVE TST  COEFA                 ; 80 IF A=0 THEN 300
        BNE   CUAD
        JMP   LINEAL
CUAD    LDAA  COEFB                 ; 90 D = B*B - 4*A*C
        LDAB  COEFB
        JSR   MULS8
        LDX   #D32
        JSR   SEXT
        LDAA  COEFA
        LDAB  COEFC
        JSR   MULS8
        LDX   #OPB
        JSR   SEXT
        LDX   #OPB
        JSR   ASL32X
        JSR   ASL32X
        LDX   #D32
        JSR   SUB32X
        LDX   #MDISC                ; 100 PRINT "DISCRIMINANTE =";D
        JSR   PSTR
        LDX   #D32
        JSR   PRINTS
        JSR   CRLF
        LDAA  COEFB                 ; P32 = -100*B
        LDAB  #-100
        JSR   MULS8
        LDX   #P32
        JSR   SEXT
        LDAA  COEFA                 ; DEN = |2*A| ,  SGNA = signo de A
        CLR   SGNA
        TSTA
        BPL   R1
        NEGA
        INC   SGNA
R1      TAB
        CLRA
        ASLB
        ROLA
        STD   DEN
        LDX   #D32                  ; OP = |D| * 10000
        JSR   TOOPB
        LDX   #OP
        JSR   FROMOPB
        LDAA  D32
        STAA  SGND
        BPL   R2
        LDX   #OP
        JSR   NEG32X
R2      LDX   #OP
        JSR   MUL10X
        JSR   MUL10X
        JSR   MUL10X
        JSR   MUL10X
        JSR   ISQRT                 ; S32 = RAIZ(|D|*10000) = 100*SQR(|D|)
        LDX   #RES
        JSR   TOOPB
        LDX   #S32
        JSR   FROMOPB
        TST   SGND                  ; 110 IF D<0 THEN 200
        BMI   COMPLEJ
        LDX   #D32                  ; 120 IF D=0 THEN 170
        JSR   TST32X
        BEQ   DOBLE
        LDX   #MREAL                ; 130 PRINT "DOS RAICES REALES"
        JSR   PSTR
        JSR   ALCD
        LDX   #MX1                  ; 140 PRINT "X1=";(-B+SQR(D))/(2*A)
        JSR   PSTR
        LDX   #P32
        JSR   TOOPB
        LDX   #NUM
        JSR   FROMOPB
        LDX   #S32
        JSR   TOOPB
        LDX   #NUM
        JSR   ADD32X
        JSR   DIVPR
        JSR   LINEA2
        LDX   #MX2                  ; 150 PRINT "X2=";(-B-SQR(D))/(2*A)
        JSR   PSTR
        LDX   #P32
        JSR   TOOPB
        LDX   #NUM
        JSR   FROMOPB
        LDX   #S32
        JSR   TOOPB
        LDX   #NUM
        JSR   SUB32X
        JSR   DIVPR
        JMP   CRLF
DOBLE   LDX   #MDOBLE               ; 170 PRINT "RAIZ DOBLE"
        JSR   PSTR
        JSR   ALCD
        LDX   #MX12                 ; 180 PRINT "X1=X2=";-B/(2*A)
        JSR   PSTR
        JSR   PRRE
        JMP   CRLF
COMPLEJ LDX   #MCOMP                ; 200 PRINT "RAICES COMPLEJAS"
        JSR   PSTR
        JSR   ALCD
        LDX   #MX1                  ; 230 PRINT "X1=";R;"+";I;"i"
        JSR   PSTR
        JSR   PRRE
        LDAA  #'+'
        JSR   PUTC
        JSR   PRIM
        JSR   LINEA2
        LDX   #MX2                  ; 240 PRINT "X2=";R;"-";I;"i"
        JSR   PSTR
        JSR   PRRE
        LDAA  #'-'
        JSR   PUTC
        JSR   PRIM
        JMP   CRLF

PRRE    LDX   #P32                  ; 210 R = -B/(2*A)
        JSR   TOOPB
        LDX   #NUM
        JSR   FROMOPB
        JMP   DIVPR
PRIM    LDX   #S32                  ; 220 I = SQR(-D)/ABS(2*A)
        JSR   TOOPB
        LDX   #NUM
        JSR   FROMOPB
        LDAA  SGNA
        PSHA
        CLR   SGNA
        JSR   DIVPR
        PULA
        STAA  SGNA
        LDAA  #'i'
        JMP   PUTC

LINEAL  LDX   #MLIN                 ; 300 PRINT "ECUACION LINEAL"
        JSR   PSTR
        TST   COEFB                 ; 310 IF B<>0 THEN PRINT "X=";-C/B
        BNE   LIN1
        TST   COEFC
        BNE   LIN0
        LDX   #MTODO                ; 320 PRINT "TODO X ES SOLUCION"
        JMP   PSTR
LIN0    LDX   #MNADA                ; 330 PRINT "SIN SOLUCION"
        JMP   PSTR
LIN1    LDAA  COEFC                 ; NUM = -100*C ,  DEN = |B|
        LDAB  #-100
        JSR   MULS8
        LDX   #NUM
        JSR   SEXT
        LDAA  COEFB
        CLR   SGNA
        TSTA
        BPL   L2
        NEGA
        INC   SGNA
L2      TAB
        CLRA
        STD   DEN
        JSR   ALCD
        LDX   #MXL
        JSR   PSTR
        JSR   DIVPR
        JMP   CRLF

ALCD    LDAA  #$01                  ; activa la copia al LCD (línea 1)
        JSR   LCDCMD
        LDAA  #$80
        JSR   LCDCMD
        LDAA  #1
        STAA  LCDF
        RTS
LINEA2  JSR   CRLF                  ; salto de línea en PuTTY y en el LCD
        LDAA  #$C0
        JMP   LCDCMD

* ======================================================== INPUT de un entero
INNUM   STX   PPTR                  ; X -> pregunta.  Regresa A = valor
IN0     LDX   PPTR
        JSR   PSTR
        CLR   VAL
        CLR   NEGF
        CLR   NDIG
        CLR   ERRF
IN1     JSR   INCH
        CMPA  #$0D
        BEQ   INFIN
        CMPA  #$7F                  ; retroceso: vuelve a preguntar
        BEQ   INBS
        CMPA  #$08
        BEQ   INBS
        CMPA  #'-'
        BNE   IN2
        JSR   PUTC
        TST   NDIG
        BNE   INMAL
        TST   NEGF
        BNE   INMAL
        INC   NEGF
        BRA   IN1
IN2     CMPA  #'0'
        BCS   IN1                   ; ignora lo que no es dígito
        CMPA  #'9'+1
        BCC   IN1
        JSR   PUTC
        SUBA  #'0'
        STAA  TMP8
        LDAA  VAL                   ; VAL = VAL*10 + dígito
        LDAB  #10
        MUL
        ADDB  TMP8
        ADCA  #0
        TSTA
        BNE   INMAL
        CMPB  #128
        BCC   INMAL
        STAB  VAL
        INC   NDIG
        BRA   IN1
INMAL   INC   ERRF
        BRA   IN1
INBS    JSR   CRLF
        JMP   IN0
INFIN   JSR   CRLF
        TST   ERRF
        BNE   INERR
        TST   NDIG
        BEQ   INERR
        LDAA  VAL
        TST   NEGF
        BEQ   IN9
        NEGA
IN9     RTS
INERR   LDX   #MRANGO               ; como el "?REDO FROM START" de BASIC
        JSR   PSTR
        JMP   IN0

* ======================================================== salida
PUTC    JSR   OUTCH                 ; A -> PuTTY (y LCD si LCDF=1)
        TST   LCDF
        BEQ   PC9
        JSR   LCDCHR
PC9     RTS
PSTR    LDAA  0,X                   ; X -> cadena terminada en 0
        BEQ   PS9
        JSR   PUTC
        INX
        BRA   PSTR
PS9     RTS

* ---- DIVPR: imprime NUM/(DEN con signo SGNA) en centésimas: [-]nnn.dd
DIVPR   CLR   NEGF
        LDAA  NUM
        BPL   DP1
        INC   NEGF
        LDX   #NUM
        JSR   NEG32X
DP1     LDAA  SGNA
        EORA  NEGF
        STAA  NEGF
        LDX   #OPB                  ; redondeo: NUM += DEN/2
        JSR   CLR32X
        LDD   DEN
        LSRA
        RORB
        STD   OPB+2
        LDX   #NUM
        JSR   ADD32X
        JSR   DIV32                 ; NUM = centésimas
        LDX   #NUM
        JSR   TST32X
        BEQ   DP2
        TST   NEGF
        BEQ   DP2
        LDAA  #'-'
        JSR   PUTC
DP2     LDD   DEN                   ; entero = NUM/100 , FRAC = residuo
        STD   DENS
        LDD   #100
        STD   DEN
        JSR   DIV32
        LDAA  REM+1
        STAA  FRAC
        LDD   DENS
        STD   DEN
        JSR   PRNUM
        LDAA  #'.'
        JSR   PUTC
        LDAA  FRAC
        LDAB  #'0'                  ; dos dígitos de FRAC
P2D1    CMPA  #10
        BCS   P2D2
        SUBA  #10
        INCB
        BRA   P2D1
P2D2    PSHA
        TBA
        JSR   PUTC
        PULA
        ADDA  #'0'
        JMP   PUTC

* ---- PRINTS: entero con signo de 32 bits en (X)
PRINTS  JSR   TOOPB
        LDX   #NUM
        JSR   FROMOPB
        LDAA  NUM
        BPL   PRNUM
        LDAA  #'-'
        JSR   PUTC
        LDX   #NUM
        JSR   NEG32X
* ---- PRNUM: NUM (sin signo) en decimal
PRNUM   LDD   DEN
        PSHB
        PSHA
        LDD   #10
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
        JSR   TST32X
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
        PULA
        PULB
        STD   DEN
        RTS

* ======================================================== aritmética
* ---- MULS8: A * B con signo -> D (16 bits con signo)
MULS8   CLR   SGN
        TSTA
        BPL   MS1
        NEGA
        INC   SGN
MS1     TSTB
        BPL   MS2
        NEGB
        INC   SGN
MS2     MUL
        PSHB
        LDAB  SGN
        LSRB                        ; C = bit 0 de SGN
        PULB
        BCC   MS9
        COMA                        ; D = -D
        COMB
        ADDB  #1
        ADCA  #0
MS9     RTS

* ---- SEXT: D (16 bits con signo) -> 32 bits en (X)
SEXT    STAA  2,X
        STAB  3,X
        CLR   0,X
        CLR   1,X
        TSTA
        BPL   SX9
        COM   0,X
        COM   1,X
SX9     RTS

* ---- operaciones de 32 bits sobre (X); el segundo operando está en OPB
TOOPB   LDAA  0,X                   ; OPB <- (X)
        STAA  OPB
        LDAA  1,X
        STAA  OPB+1
        LDAA  2,X
        STAA  OPB+2
        LDAA  3,X
        STAA  OPB+3
        RTS
FROMOPB LDAA  OPB                   ; (X) <- OPB
        STAA  0,X
        LDAA  OPB+1
        STAA  1,X
        LDAA  OPB+2
        STAA  2,X
        LDAA  OPB+3
        STAA  3,X
        RTS
CLR32X  CLR   0,X
        CLR   1,X
        CLR   2,X
        CLR   3,X
        RTS
TST32X  LDAA  0,X                   ; Z = 1 si (X) = 0
        ORAA  1,X
        ORAA  2,X
        ORAA  3,X
        RTS
ADD32X  LDAA  3,X                   ; (X) <- (X) + OPB
        ADDA  OPB+3
        STAA  3,X
        LDAA  2,X
        ADCA  OPB+2
        STAA  2,X
        LDAA  1,X
        ADCA  OPB+1
        STAA  1,X
        LDAA  0,X
        ADCA  OPB
        STAA  0,X
        RTS
SUB32X  LDAA  3,X                   ; (X) <- (X) - OPB
        SUBA  OPB+3
        STAA  3,X
        LDAA  2,X
        SBCA  OPB+2
        STAA  2,X
        LDAA  1,X
        SBCA  OPB+1
        STAA  1,X
        LDAA  0,X
        SBCA  OPB
        STAA  0,X
        RTS
CMP32X  LDAA  3,X                   ; C = 1 si (X) < OPB (sin signo)
        SUBA  OPB+3
        LDAA  2,X
        SBCA  OPB+2
        LDAA  1,X
        SBCA  OPB+1
        LDAA  0,X
        SBCA  OPB
        RTS
NEG32X  COM   0,X                   ; (X) <- -(X)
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
ASL32X  ASL   3,X                   ; (X) <- (X) * 2
        ROL   2,X
        ROL   1,X
        ROL   0,X
        RTS
LSR32X  LSR   0,X                   ; (X) <- (X) / 2
        ROR   1,X
        ROR   2,X
        ROR   3,X
        RTS
MUL10X  JSR   TOOPB                 ; (X) <- (X) * 10 = (4V + V) * 2
        JSR   ASL32X
        JSR   ASL32X
        JSR   ADD32X
        JMP   ASL32X

* ---- DIV32: NUM <- NUM / DEN , REM <- residuo  (corrimiento y resta)
DIV32   CLR   REM
        CLR   REM+1
        LDAA  #32
        STAA  CNT
DV1     LDX   #NUM
        JSR   ASL32X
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

* ---- ISQRT: RES <- parte entera de RAIZ(OP)   (método bit a bit)
ISQRT   LDX   #RES
        JSR   CLR32X
        LDX   #ONE
        JSR   CLR32X
        LDAA  #$40                  ; ONE = 2^30
        STAA  ONE
IQ1     LDX   #ONE                  ; mientras ONE > OP: ONE = ONE/4
        JSR   TOOPB
        LDX   #OP
        JSR   CMP32X
        BCC   IQ2
        LDX   #ONE
        JSR   LSR32X
        JSR   LSR32X
        BRA   IQ1
IQ2     LDX   #ONE                  ; mientras ONE <> 0
        JSR   TST32X
        BEQ   IQ9
        LDX   #RES                  ; TMP = RES + ONE
        JSR   TOOPB
        LDX   #TMP
        JSR   FROMOPB
        LDX   #ONE
        JSR   TOOPB
        LDX   #TMP
        JSR   ADD32X
        LDX   #TMP                  ; si OP >= TMP
        JSR   TOOPB
        LDX   #OP
        JSR   CMP32X
        BCS   IQ3
        JSR   SUB32X                ;   OP = OP - TMP
        LDX   #RES                  ;   RES = RES/2 + ONE
        JSR   LSR32X
        LDX   #ONE
        JSR   TOOPB
        LDX   #RES
        JSR   ADD32X
        BRA   IQ4
IQ3     LDX   #RES                  ; si no: RES = RES/2
        JSR   LSR32X
IQ4     LDX   #ONE                  ; ONE = ONE/4
        JSR   LSR32X
        JSR   LSR32X
        BRA   IQ2
IQ9     RTS

* ======================================================== textos
MTIT    FCB   $0D,$0A
        FCC   "SOLUCION DE A*X^2 + B*X + C = 0"
        FCB   $0D,$0A
        FCC   "(coeficientes enteros de -127 a 127)"
        FCB   $0D,$0A,0
MA      FCC   "A? "
        FCB   0
MB      FCC   "B? "
        FCB   0
MC      FCC   "C? "
        FCB   0
MRANGO  FCC   "?FUERA DE RANGO (-127..127), REPITA"
        FCB   $0D,$0A,0
MDISC   FCC   "DISCRIMINANTE = "
        FCB   0
MREAL   FCC   "DOS RAICES REALES"
        FCB   $0D,$0A,0
MDOBLE  FCC   "RAIZ DOBLE"
        FCB   $0D,$0A,0
MCOMP   FCC   "RAICES COMPLEJAS"
        FCB   $0D,$0A,0
MLIN    FCC   "ECUACION LINEAL"
        FCB   $0D,$0A,0
MTODO   FCC   "TODO X ES SOLUCION"
        FCB   $0D,$0A,0
MNADA   FCC   "SIN SOLUCION"
        FCB   $0D,$0A,0
MX1     FCC   "X1="
        FCB   0
MX2     FCC   "X2="
        FCB   0
MX12    FCC   "X1=X2="
        FCB   0
MXL     FCC   "X="
        FCB   0
MOTRA   FCB   $0D,$0A
        FCC   "OTRA ECUACION (S/N)? "
        FCB   0
FINPROG EQU   *
