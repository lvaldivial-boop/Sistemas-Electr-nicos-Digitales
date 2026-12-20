* ==========================================================================
*  ejemplo_usuario.asm  -  Programa de usuario para cargar con el monitor
*
*   1. python3 ensamblador.py ../programas/ejemplo_usuario.asm
*   2. En PuTTY:  L   y pegue el contenido de ejemplo_usuario.s19
*   3. En PuTTY:  G 0100
*
*  Saluda por el puerto serie y en el LCD, cuenta de 0 a 15 en los LEDs
*  mostrando cada valor en PuTTY, y termina con SWI (el monitor muestra
*  los registros).  NO use ORG $FFxx: los vectores son del monitor.
* ==========================================================================
OUTCH   EQU   $0A03         ; rutinas del monitor (tabla de saltos)
OUTSTR  EQU   $0A09
OUTHEX  EQU   $0A0C
CRLF    EQU   $0A0F
LCDCMD  EQU   $0A12
LCDCHR  EQU   $0A15
PORTA   EQU   $1000

        ORG   $0100
INICIO  LDX   #SALUDO
        JSR   OUTSTR
        LDAA  #$C0          ; LCD línea 2
        JSR   LCDCMD
        LDX   #SALUDO+2
LCD1    LDAA  0,X
        CMPA  #' '+1
        BCS   CUENTA        ; hasta el primer espacio
        JSR   LCDCHR
        INX
        BRA   LCD1
CUENTA  CLRB
LAZO    STAB  PORTA
        TBA
        JSR   OUTHEX
        LDAA  #' '+0
        JSR   OUTCH
        INCB
        CMPB  #16
        BNE   LAZO
        JSR   CRLF
        LDAA  #$5A          ; valores para ver en el volcado de registros
        LDX   #$1234
        SWI                 ; regresa al monitor

SALUDO  FCB   $0D,$0A
        FCC   "Hola desde el programa de usuario!"
        FCB   $0D,$0A,0
