* ==========================================================================
*  Apéndice B, Ejemplo ilustrativo 1 (Savage & Vázquez) - versión para el monitor
*  Original: ORG $0001, pila en $003F y BRA INI al final.  Aquí se reubica en
*  $0200, los datos pasan de $002D-$002F a $032D-$032F (la página $00 es del
*  monitor) y termina con SWI para ver los registros.
*  Resultado esperado:  SWI ... A=EA      D 0320 ->  032D: B5  032E: EA  032F: 80
* ==========================================================================
        ORG   $0200
INICIO  LDAA  #$36
        LDAB  #$7F
        ABA                 ; A = $36 + $7F = $B5
        STAA  $032D
        JSR   SUB1          ; A = $6A
        SUBA  $032F         ; A = $6A - $80 = $EA
        STAA  $032E
        SWI
SUB1    ASLA
        RTS
        ORG   $032F
        FCB   $80
