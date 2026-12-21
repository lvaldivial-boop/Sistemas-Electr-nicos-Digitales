* ==========================================================================
*  monitor.asm  -  Monitor por puerto serie para la computadora HC11
*                  (AMIBA 7, PuTTY a 9600 8N1).   Programa cargado por defecto.
*
*  Comandos (se escriben en PuTTY y se terminan con Enter):
*     H  o  ?          ayuda
*     D [dir]          muestra 64 bytes a partir de dir (sin dir: continúa)
*     M dir            modifica memoria: muestra "dir valor", escriba un
*                      byte hex + Enter para cambiarlo, sólo Enter para
*                      avanzar, "." + Enter para terminar
*     G dir            ejecuta el programa en dir (JSR). Regresa con RTS o SWI
*     L                carga un archivo S19 (pegarlo en PuTTY con clic derecho)
*     B                entra al intérprete BASIC ($1100, ver basic.asm)
*
*  Mapa de memoria (RAM de 32 KB, $0000-$7FFF):
*     $0000-$007F  variables del monitor      $0080-$00FF  pila del monitor
*     $0100-$09FF  programas del usuario      $0A00-$0FFF  monitor
*     $1000-$10FF  puertos de E/S             $1100-$7FEF  programas / datos
*     $7FF0-$7FFF  vectores ($FFF0-$FFFF se reflejan aquí)
*
*  Rutinas para el usuario (tabla de saltos fija en $0A00):
*     $0A00 MONITOR  regresa al monitor        $0A03 OUTCH   A -> PuTTY
*     $0A06 INCH     espera tecla -> A          $0A09 OUTSTR  X -> cadena (fin 0)
*     $0A0C OUTHEX   A en hex                   $0A0F CRLF    salto de línea
*     $0A12 LCDCMD   A -> comando LCD           $0A15 LCDCHR  A -> carácter LCD
*  Pseudo-vectores (el usuario escribe la dirección de su rutina):
*     $0040 UVIRQ  (IRQ)     $0042 UVXIRQ  (XIRQ)    -- terminan con RTI
* ==========================================================================
PORTA   EQU   $1000
DISPB   EQU   $1004
DISPH   EQU   $1005
LCDC    EQU   $1010
LCDD    EQU   $1011
SCSR    EQU   $102E
SCDR    EQU   $102F

* ---- variables del monitor
VALOR   EQU   $0000         ; 2 bytes: número leído
TMP     EQU   $0002         ; 2 bytes
ULTDIR  EQU   $0004         ; 2 bytes: siguiente dirección de D
NDIG    EQU   $0006
CNTL    EQU   $0007
CNTB    EQU   $0008
LCNT    EQU   $0009
CHK     EQU   $000A
ERRS    EQU   $000B
TMPB    EQU   $000C
LINEA   EQU   $0010         ; 24 bytes: línea de comando
UVIRQ   EQU   $0040
UVXIRQ  EQU   $0042
PILA    EQU   $00FF

        ORG   $0A00
* ---- tabla de saltos
        JMP   MONITOR       ; $0A00
        JMP   OUTCH         ; $0A03
        JMP   INCH          ; $0A06
        JMP   OUTSTR        ; $0A09
        JMP   OUTHEX        ; $0A0C
        JMP   CRLF          ; $0A0F
        JMP   LCDCMD        ; $0A12
        JMP   LCDCHR        ; $0A15

* ==========================================================================
MONITOR LDS   #PILA
        LDX   #RTIDEF       ; pseudo-vectores por omisión
        STX   UVIRQ
        STX   UVXIRQ
        LDX   #$0100
        STX   ULTDIR
        CLR   DISPH
        CLR   DISPB
        LDX   #MBANNER
        JSR   OUTSTR
        LDAA  #$01          ; LCD: borrar y escribir la línea 1
        JSR   LCDCMD
        LDX   #MLCD
        JSR   LCDSTR

PROMPT  LDS   #PILA
        JSR   LCDL2         ; limpia la línea 2 del LCD
        LDX   #MPROMPT
        JSR   OUTSTR
        JSR   GETLINE
        LDX   #LINEA
        JSR   SKIPSP
        LDAA  0,X
        BEQ   PROMPT
        INX
        CMPA  #'D'
        BNE   P1
        JMP   CMDD
P1      CMPA  #'M'
        BNE   P2
        JMP   CMDM
P2      CMPA  #'G'
        BNE   P3
        JMP   CMDG
P3      CMPA  #'L'
        BNE   P4
        JMP   CMDL
P4      CMPA  #'B'
        BNE   P5
        JMP   $1100         ; intérprete BASIC (si está cargado)
P5      CMPA  #'H'
        BEQ   CMDH
        CMPA  #'?'
        BEQ   CMDH
ERROR   LDX   #MERROR
        JSR   OUTSTR
        BRA   PROMPT

CMDH    LDX   #MAYUDA
        JSR   OUTSTR
        BRA   PROMPT

* ---- D [dir] : volcado de 64 bytes ---------------------------------------
CMDD    JSR   SKIPSP
        JSR   GETHEX
        BCC   CD0
        LDX   ULTDIR
        STX   VALOR
CD0     LDX   VALOR
        LDAA  #4
        STAA  CNTL
CDL     STX   TMP
        LDD   TMP
        JSR   OUT4HX
        LDAA  #':'
        JSR   OUTCH
        LDAA  #16
        STAA  CNTB
CDB     JSR   OUTSP
        LDAA  0,X
        JSR   OUTHEX
        INX
        DEC   CNTB
        BNE   CDB
        JSR   CRLF
        DEC   CNTL
        BNE   CDL
        STX   ULTDIR
        JMP   PROMPT

* ---- M dir : modificar memoria --------------------------------------------
CMDM    JSR   SKIPSP
        JSR   GETHEX
        BCC   *+5
        JMP   ERROR
        LDX   VALOR
CM1     STX   TMP
        LDD   TMP
        JSR   OUT4HX
        JSR   OUTSP
        LDAA  0,X
        JSR   OUTHEX
        JSR   OUTSP
        PSHX
        JSR   GETLINE
        LDX   #LINEA
        JSR   SKIPSP
        LDAA  0,X
        CMPA  #'.'
        BEQ   CMFIN
        JSR   GETHEX
        PULX
        BCS   CM2           ; sin número: no cambia
        LDAA  VALOR+1
        STAA  0,X
CM2     INX
        BRA   CM1
CMFIN   PULX
        STX   ULTDIR
        JMP   PROMPT

* ---- G dir : ejecutar ------------------------------------------------------
CMDG    JSR   SKIPSP
        JSR   GETHEX
        BCC   *+5
        JMP   ERROR
        LDX   VALOR
        JSR   0,X
        LDX   #MFIN         ; el programa regresó con RTS
        JSR   OUTSTR
        JMP   PROMPT

* ---- L : cargar S19 --------------------------------------------------------
CMDL    LDX   #MCARGA
        JSR   OUTSTR
        CLR   ERRS
CL0     JSR   INCH          ; busca el inicio de registro 'S'
        JSR   UPCASE
        CMPA  #'S'
        BNE   CL0
        JSR   INCH
        CMPA  #'9'
        BEQ   CLFIN
        CMPA  #'1'
        BNE   CL0           ; ignora S0, S5, ...
        CLR   CHK
        JSR   GETBYT        ; cuenta
        SUBA  #3
        STAA  CNTB
        JSR   GETBYT        ; dirección
        STAA  TMP
        JSR   GETBYT
        STAA  TMP+1
        LDX   TMP
CL1     TST   CNTB
        BEQ   CL2
        JSR   GETBYT
        STAA  0,X
        INX
        DEC   CNTB
        BRA   CL1
CL2     JSR   GETBYT        ; suma de verificación
        LDAA  CHK
        CMPA  #$FF
        BEQ   CL3
        INC   ERRS
CL3     LDAA  #'.'
        JSR   OUTCH
        BRA   CL0
CLFIN   JSR   INCH          ; descarta el resto de la línea S9
        CMPA  #$0D
        BEQ   CLF2
        CMPA  #$0A
        BNE   CLFIN
CLF2    TST   ERRS
        BNE   CLERR
        LDX   #MOK
        JSR   OUTSTR
        JMP   PROMPT
CLERR   LDX   #MERRS19
        JSR   OUTSTR
        JMP   PROMPT

GETBYT  JSR   INCH          ; dos dígitos hex -> A, se suman a CHK
        JSR   HEXVAL
        BCS   GBERR
        ASLA
        ASLA
        ASLA
        ASLA
        STAA  TMPB
        JSR   INCH
        JSR   HEXVAL
        BCS   GBERR
        ORAA  TMPB
        PSHA
        ADDA  CHK
        STAA  CHK
        PULA
        RTS
GBERR   INC   ERRS
        CLRA
        RTS

* ---- SWI / opcode ilegal: muestra los registros y regresa al monitor -------
RSWI    TSX                 ; X -> CCR apilado
        STX   TMP
        LDX   #MSWI
        JSR   OUTSTR
        LDX   TMP
        LDAA  7,X           ; PC
        LDAB  8,X
        JSR   OUT4HX
        LDX   #MRA
        JSR   OUTSTR
        LDX   TMP
        LDAA  2,X           ; A
        JSR   OUTHEX
        LDX   #MRB
        JSR   OUTSTR
        LDX   TMP
        LDAA  1,X           ; B
        JSR   OUTHEX
        LDX   #MRX
        JSR   OUTSTR
        LDX   TMP
        LDAA  3,X           ; X
        LDAB  4,X
        JSR   OUT4HX
        LDX   #MRY
        JSR   OUTSTR
        LDX   TMP
        LDAA  5,X           ; Y
        LDAB  6,X
        JSR   OUT4HX
        LDX   #MRC
        JSR   OUTSTR
        LDX   TMP
        LDAA  0,X           ; CCR
        JSR   OUTHEX
        LDX   #MRS
        JSR   OUTSTR
        LDD   TMP           ; SP antes del SWI = TMP + 8
        ADDB  #8
        ADCA  #0
        JSR   OUT4HX
        JSR   CRLF
        JMP   PROMPT

* ---- interrupciones: saltan a los pseudo-vectores --------------------------
RIRQ    LDX   UVIRQ
        JMP   0,X
RXIRQ   LDX   UVXIRQ
        JMP   0,X
RTIDEF  RTI

* ==========================================================================
*  Rutinas de E/S
* ==========================================================================
OUTCH   PSHB                ; A -> puerto serie
OUTC1   LDAB  SCSR
        BPL   OUTC1         ; espera TDRE (bit 7)
        STAA  SCDR
        PULB
        RTS

INCH    LDAA  SCSR          ; espera un carácter -> A
        ANDA  #$20          ; RDRF
        BEQ   INCH
        LDAA  SCDR
        STAA  PORTA         ; muestra el código en los LEDs
        RTS

UPCASE  CMPA  #'a'
        BCS   UP9
        CMPA  #'z'+1
        BCC   UP9
        SUBA  #$20
UP9     RTS

OUTSTR  LDAA  0,X           ; X -> cadena terminada en 0
        BEQ   OS9
        JSR   OUTCH
        INX
        BRA   OUTSTR
OS9     RTS

CRLF    LDAA  #$0D
        JSR   OUTCH
        LDAA  #$0A
        JMP   OUTCH

OUTSP   LDAA  #$20
        JMP   OUTCH

OUT4HX  PSHB                ; D (A:B) en hex
        JSR   OUTHEX
        PULA
OUTHEX  PSHA                ; A en hex
        LSRA
        LSRA
        LSRA
        LSRA
        JSR   OUTNIB
        PULA
        ANDA  #$0F
OUTNIB  CMPA  #10
        BCS   ON1
        ADDA  #7
ON1     ADDA  #'0'
        JMP   OUTCH

* ---- HEXVAL: A (ASCII) -> valor 0..15, C=1 si no es dígito hex
HEXVAL  JSR   UPCASE
        SUBA  #'0'
        BCS   HXMAL
        CMPA  #10
        BCS   HXOK
        SUBA  #7
        CMPA  #10
        BCS   HXMAL
        CMPA  #16
        BCC   HXMAL
HXOK    CLC
        RTS
HXMAL   SEC
        RTS

* ---- SKIPSP: salta espacios en (X)
SKIPSP  LDAA  0,X
        CMPA  #$20
        BNE   SK9
        INX
        BRA   SKIPSP
SK9     RTS

* ---- GETHEX: lee hasta 4 dígitos hex en (X) -> VALOR ; C=1 si no hay
GETHEX  CLR   VALOR
        CLR   VALOR+1
        CLR   NDIG
GH1     LDAA  0,X
        JSR   HEXVAL
        BCS   GH9
        LDAB  #4
GH2     ASL   VALOR+1
        ROL   VALOR
        DECB
        BNE   GH2
        ORAA  VALOR+1
        STAA  VALOR+1
        INX
        INC   NDIG
        BRA   GH1
GH9     TST   NDIG
        BEQ   GHMAL
        CLC
        RTS
GHMAL   SEC
        RTS

* ---- GETLINE: lee una línea con eco (PuTTY y LCD) en LINEA
GETLINE LDX   #LINEA
        CLR   LCNT
GL1     JSR   INCH
        JSR   UPCASE
        CMPA  #$0D
        BEQ   GLFIN
        CMPA  #$08          ; retroceso (Ctrl-H)
        BEQ   GLBS
        CMPA  #$7F          ; retroceso de PuTTY
        BEQ   GLBS
        CMPA  #$20
        BCS   GL1           ; ignora otros controles
        LDAB  LCNT
        CMPB  #20
        BCC   GL1           ; línea llena
        STAA  0,X
        INX
        INC   LCNT
        JSR   OUTCH
        JSR   LCDCHR
        BRA   GL1
GLBS    TST   LCNT
        BEQ   GL1
        DEX
        DEC   LCNT
        LDAA  #$08
        JSR   OUTCH
        LDAA  #$20
        JSR   OUTCH
        LDAA  #$08
        JSR   OUTCH
        LDAA  #$10          ; LCD: cursor a la izquierda, espacio, izquierda
        JSR   LCDCMD
        LDAA  #$20
        JSR   LCDCHR
        LDAA  #$10
        JSR   LCDCMD
        BRA   GL1
GLFIN   CLR   0,X
        JMP   CRLF

* ---- LCD
LCDESP  PSHB
LCDE1   LDAB  LCDC
        BMI   LCDE1
        PULB
        RTS
LCDCMD  JSR   LCDESP
        STAA  LCDC
        RTS
LCDCHR  JSR   LCDESP
        STAA  LCDD
        RTS
LCDSTR  LDAA  0,X
        BEQ   LS9
        JSR   LCDCHR
        INX
        BRA   LCDSTR
LS9     RTS
LCDL2   LDAA  #$C0          ; limpia la línea 2 y deja el cursor al inicio
        JSR   LCDCMD
        LDAB  #16
LL1     LDAA  #$20
        JSR   LCDCHR
        DECB
        BNE   LL1
        LDAA  #$C0
        JMP   LCDCMD

* ---- textos
MBANNER FCB   $0D,$0A
        FCC   "Monitor HC11 - AMIBA 7 (Savage/Vazquez)"
        FCB   $0D,$0A
        FCC   "RAM 32 KB: usuario $0100-$09FF y $1100-$7FEF"
        FCB   $0D,$0A
        FCC   "H = ayuda"
        FCB   $0D,$0A,0
MLCD    FCC   "MONITOR HC11 SCI"
        FCB   0
MPROMPT FCB   $0D,$0A
        FCC   "> "
        FCB   0
MERROR  FCC   "?"
        FCB   0
MAYUDA  FCC   "D [dir]  muestra memoria"
        FCB   $0D,$0A
        FCC   "M dir    modifica memoria (. termina)"
        FCB   $0D,$0A
        FCC   "G dir    ejecuta (regresa con RTS o SWI)"
        FCB   $0D,$0A
        FCC   "L        carga S19 (pegue el archivo)"
        FCB   $0D,$0A
        FCC   "B        BASIC"
        FCB   0
MCARGA  FCC   "Pegue el archivo S19..."
        FCB   $0D,$0A,0
MOK     FCB   $0D,$0A
        FCC   "Carga OK"
        FCB   0
MERRS19 FCB   $0D,$0A
        FCC   "Error de suma en S19"
        FCB   0
MFIN    FCB   $0D,$0A
        FCC   "Fin del programa"
        FCB   0
MSWI    FCB   $0D,$0A
        FCC   "SWI PC="
        FCB   0
MRA     FCC   " A="
        FCB   0
MRB     FCC   " B="
        FCB   0
MRX     FCC   " X="
        FCB   0
MRY     FCC   " Y="
        FCB   0
MRC     FCC   " CCR="
        FCB   0
MRS     FCC   " SP="
        FCB   0
FINMON  EQU   *

* ---- vectores
        ORG   $FFF2
        FDB   RIRQ          ; IRQ
        FDB   RXIRQ         ; XIRQ
        FDB   RSWI          ; SWI
        FDB   RSWI          ; opcode ilegal
        ORG   $FFFE
        FDB   MONITOR       ; RESET
