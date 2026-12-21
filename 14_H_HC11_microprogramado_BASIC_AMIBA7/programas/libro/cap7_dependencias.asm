* ==========================================================================
*  Capítulo 7.4-7.5 "Riesgos por dependencias de datos" - adaptado
*  Libro:  ldab #1234 / ldaa #5678 / aba / abx / anda #6011 / oraa #FF00 / staa 1000
*  Aquí se usan los bytes altos de cada dato.  En esta arquitectura secuencial
*  (microprogramada) no hay riesgos: no hacen falta los NOP del libro.
*  Resultado esperado:  SWI ... A=FF B=12 X=0212   y todos los LEDs encendidos
*  (X = $0200 que deja el comando G + B)
* ==========================================================================
        ORG   $0200
INICIO  LDAB  #$12
        LDAA  #$56
        ABA                 ; A = $68  (depende de ldab y ldaa)
        ABX                 ; X = X + $12 (depende de ldab)
        ANDA  #$60          ; A = $60  (depende de aba)
        ORAA  #$FF          ; A = $FF  (depende de anda)
        STAA  $1000         ; LEDs     (depende de oraa)
        SWI
