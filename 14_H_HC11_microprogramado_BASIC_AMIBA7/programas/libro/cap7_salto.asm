* ==========================================================================
*  Capítulo 7.6 "Riesgos por saltos" - adaptado
*  Libro: 0x0400 bmi 07 / anda #0013 / orab #FFFF / adda #0010 / ...
*                0x0408 ldaa #1000 / ldab #8080
*  Si el salto se toma, las tres instrucciones intermedias NO se ejecutan.
*  Resultado esperado:  SWI ... A=10 B=80 y LEDs = $80   (se toma el salto)
*  Para ver el caso sin salto cambie LDAA #$F0 por LDAA #$70 (N = 0):
*  entonces se ejecutan ANDA/ORAB/ADDA y queda A=20 B=FF, LEDs = $FF.
* ==========================================================================
        ORG   $0200
INICIO  CLRB
        LDAA  #$F0          ; N = 1
        BMI   SALTO
        ANDA  #$13          ; no se ejecutan si el salto se toma
        ORAB  #$FF
        ADDA  #$10
        STAB  $1000         ; (sin salto) LEDs = $FF
        SWI
SALTO   LDAA  #$10
        LDAB  #$80
        STAB  $1000         ; (con salto) LEDs = $80
        SWI
