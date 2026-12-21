* ==========================================================================
*  demo_amiba.asm  -  Programa de demostración para la tarjeta Amiba 2
*
*   - LEDs (PORTA)          = estado de los switches (PORTC)
*   - Display, 2 dígitos der.(DISPB) = contador que avanza ~4 veces por segundo
*                                       (en modo RÁPIDO)
*   - Display, dígitos 3-4  (DISPH) = número de veces que se presionó IRQ (PB2)
*   - XIRQ (PB3) pone ambos contadores en cero
*   - El contador se incrementa de 1 en 1, o de 10 en 10 si el switch S8 está
*     arriba (usa MUL: incremento = 1 + 9*S8)
* ==========================================================================
PORTA   EQU   $1000         ; salida  -> LEDs
PORTC   EQU   $1003         ; entrada <- switches
DISPB   EQU   $1004         ; salida  -> display (byte bajo)
DISPH   EQU   $1005         ; salida  -> display (byte alto)

        ORG   $0000
INICIO  LDS   #$03EF        ; pila debajo de los vectores
        CLR   CUENTA
        CLR   NIRQ
        CLR   DISPB
        CLR   DISPH
        LDAA  #$00
        TAP                 ; I = 0 y X = 0 : habilita IRQ y XIRQ

CICLO   LDAA  PORTC         ; switches -> LEDs
        STAA  PORTA
        LSRA                ; S8 (bit 7) -> bit 0
        LSRA
        LSRA
        LSRA
        LSRA
        LSRA
        LSRA
        LDAB  #9
        MUL                 ; D = S8 * 9
        INCB                ; B = 1 o 10
        TBA
        ADDA  CUENTA
        STAA  CUENTA
        STAA  DISPB
        LDAB  #10           ; ~10 x 26 ms
        JSR   RETARDO
        BRA   CICLO

* ---- retardo: B veces un lazo de 65535 vueltas
RETARDO PSHX
RET1    LDX   #$FFFF
RET2    DEX
        BNE   RET2
        DECB
        BNE   RET1
        PULX
        RTS

* ---- interrupción IRQ: cuenta pulsaciones
RIRQ    INC   NIRQ
        LDAA  NIRQ
        STAA  DISPH
        RTI

* ---- interrupción XIRQ: borra contadores
RXIRQ   CLR   NIRQ
        CLR   CUENTA
        CLR   DISPH
        CLR   DISPB
        RTI

* ---- SWI / opcode ilegal: se queda detenido mostrando $EE
RTRAMPA LDAA  #$EE
        STAA  DISPH
        STAA  DISPB
ALTO    BRA   ALTO

        ORG   $0300
CUENTA  RMB   1
NIRQ    RMB   1

* ---- vectores (la RAM de 1 KB se refleja en todo el mapa: $FFF2 = $3F2)
        ORG   $FFF2
        FDB   RIRQ          ; $FFF2 IRQ
        FDB   RXIRQ         ; $FFF4 XIRQ
        FDB   RTRAMPA       ; $FFF6 SWI
        FDB   RTRAMPA       ; $FFF8 opcode ilegal
        ORG   $FFFE
        FDB   INICIO        ; $FFFE RESET
