* ==========================================================================
*  demo_lcd.asm  -  Demostración para la AMIBA 7 con la pantalla LCD 2x16
*                   (puerto P5).  Es el programa cargado por defecto.
*
*   - LEDs (PORTA)  = switches (PORTC)
*   - Display (DISPH:DISPB) = número de IRQ : contador
*   - contador += 1, o += 10 si SW8 está arriba (usa MUL)
*   - IRQ (joystick arriba) cuenta pulsaciones, XIRQ (abajo) borra todo
*   - LCD   línea 1:  "HC11 AMIBA 7 LCD"
*           línea 2:  "SW=xx C=xx I=xx "   (valores en hexadecimal)
*
*  Registros del LCD:
*     $1010 LCDC  escritura: comando      lectura: bit 7 = ocupado
*     $1011 LCDD  escritura: carácter
* ==========================================================================
PORTA   EQU   $1000
PORTC   EQU   $1003
DISPB   EQU   $1004
DISPH   EQU   $1005
LCDC    EQU   $1010
LCDD    EQU   $1011

        ORG   $0000
INICIO  LDS   #$03EF
        CLR   CUENTA
        CLR   NIRQ
        CLR   LINEA1
        CLR   DISPB
        CLR   DISPH
        LDAA  #$00
        TAP                 ; habilita IRQ y XIRQ

CICLO   LDAA  PORTC         ; switches -> LEDs
        STAA  PORTA
        LSRA                ; SW8 -> bit 0
        LSRA
        LSRA
        LSRA
        LSRA
        LSRA
        LSRA
        LDAB  #9
        MUL                 ; B = SW8 * 9
        INCB                ; incremento = 1 o 10
        TBA
        ADDA  CUENTA
        STAA  CUENTA
        STAA  DISPB

        TST   LINEA1        ; ¿ya se escribió la línea 1?
        BNE   CICLO2
        LDAA  #$01          ; borrar pantalla
        JSR   LCDCMD
        LDAA  #$80          ; cursor al inicio de la línea 1
        JSR   LCDCMD
        LDX   #TXT1
        JSR   LCDSTR
        INC   LINEA1

CICLO2  LDAA  #$C0          ; cursor al inicio de la línea 2
        JSR   LCDCMD
        LDX   #TXT2
        JSR   LCDSTR
        LDAA  PORTC
        JSR   LCDHEX
        LDX   #TXT3
        JSR   LCDSTR
        LDAA  CUENTA
        JSR   LCDHEX
        LDX   #TXT4
        JSR   LCDSTR
        LDAA  NIRQ
        JSR   LCDHEX
        LDAA  #$20
        JSR   LCDCHR

        LDAB  #10           ; ~0.26 s
        JSR   RETARDO
        BRA   CICLO

* ---- rutinas del LCD -------------------------------------------------------
LCDESP  PSHB                ; espera a que el LCD esté libre
LCDE1   LDAB  LCDC
        BMI   LCDE1         ; bit 7 = ocupado
        PULB
        RTS

LCDCMD  JSR   LCDESP        ; A = comando
        STAA  LCDC
        RTS

LCDCHR  JSR   LCDESP        ; A = carácter ASCII
        STAA  LCDD
        RTS

LCDSTR  LDAA  0,X           ; X -> cadena terminada en 0
        BEQ   LCDS9
        JSR   LCDCHR
        INX
        BRA   LCDSTR
LCDS9   RTS

LCDHEX  PSHA                ; A en hexadecimal (2 caracteres)
        LSRA
        LSRA
        LSRA
        LSRA
        JSR   NIBBLE
        PULA
        ANDA  #$0F
NIBBLE  CMPA  #10
        BCS   NIB1
        ADDA  #7            ; 'A'-'9'-1
NIB1    ADDA  #'0'
        BRA   LCDCHR

* ---- retardo: B veces un lazo de 65535 vueltas -----------------------------
RETARDO PSHX
RET1    LDX   #$FFFF
RET2    DEX
        BNE   RET2
        DECB
        BNE   RET1
        PULX
        RTS

* ---- interrupciones --------------------------------------------------------
RIRQ    INC   NIRQ          ; IRQ: cuenta pulsaciones
        LDAA  NIRQ
        STAA  DISPH
        RTI

RXIRQ   CLR   NIRQ          ; XIRQ: borra contadores
        CLR   CUENTA
        CLR   DISPH
        CLR   DISPB
        RTI

RTRAMPA LDAA  #$EE          ; SWI / opcode ilegal
        STAA  DISPH
        STAA  DISPB
ALTO    BRA   ALTO

* ---- textos ----------------------------------------------------------------
TXT1    FCC   "HC11 AMIBA 7 LCD"
        FCB   0
TXT2    FCC   "SW="
        FCB   0
TXT3    FCC   " C="
        FCB   0
TXT4    FCC   " I="
        FCB   0

        ORG   $0300
CUENTA  RMB   1
NIRQ    RMB   1
LINEA1  RMB   1

* ---- vectores ($FFF2..$FFFF = $3F2..$3FF de la RAM de 1 KB)
        ORG   $FFF2
        FDB   RIRQ
        FDB   RXIRQ
        FDB   RTRAMPA
        FDB   RTRAMPA
        ORG   $FFFE
        FDB   INICIO
