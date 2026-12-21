* ==========================================================================
*  Capítulo 7.7 / 6.3.11 "Atención a interrupciones" - práctica con el monitor
*  Instala una rutina de IRQ en el pseudo-vector $0040 y la habilita.
*  Cada vez que mueve el joystick ARRIBA (IRQ) se incrementa el contador:
*  se ve en los LEDs y en PuTTY.  Presione cualquier tecla en PuTTY para
*  regresar al monitor (con SWI, muestra los registros).
* ==========================================================================
UVIRQ   EQU   $0040
OUTSTR  EQU   $0A09
OUTHEX  EQU   $0A0C
CRLF    EQU   $0A0F
PORTA   EQU   $1000
SCSR    EQU   $102E
SCDR    EQU   $102F
        ORG   $0200
INICIO  LDX   #RIRQ
        STX   UVIRQ
        CLR   CUENTA
        CLR   MOSTRADO
        LDX   #MSJ
        JSR   OUTSTR
        CLI                 ; habilita IRQ
ESPERA  LDAA  CUENTA
        CMPA  MOSTRADO
        BEQ   TECLA
        STAA  MOSTRADO      ; hubo interrupción: la reporta
        JSR   OUTHEX
        JSR   CRLF
TECLA   LDAA  SCSR
        ANDA  #$20          ; ¿llegó una tecla?
        BEQ   ESPERA
        LDAA  SCDR
        SEI
        LDAA  CUENTA
        SWI
RIRQ    INC   CUENTA        ; rutina de atención (termina con RTI)
        LDAA  CUENTA
        STAA  PORTA
        RTI
MSJ     FCC   "Mueva el joystick ARRIBA (IRQ); una tecla regresa al monitor"
        FCB   $0D,$0A,0
CUENTA  RMB   1
MOSTRADO RMB  1
