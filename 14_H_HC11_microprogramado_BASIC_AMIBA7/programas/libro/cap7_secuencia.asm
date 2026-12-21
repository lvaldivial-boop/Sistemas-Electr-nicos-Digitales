* ==========================================================================
*  Capítulo 7.3.8 "Ejecución de múltiples instrucciones" - adaptado
*  En el libro (arquitectura segmentada) los inmediatos son de 16 bits:
*     ldaa #0080 / ldab #4000 / inx / staa 1000      con IX = $2232
*  Aquí se usan los bytes equivalentes.  $1000 es PORTA: los LEDs muestran $80.
*  Resultado esperado:  SWI ... A=80 B=40 X=2233   y LED8 encendido
* ==========================================================================
        ORG   $0200
INICIO  LDX   #$2232        ; condición inicial del libro
        LDAA  #$80
        LDAB  #$40
        INX
        STAA  $1000
        SWI
