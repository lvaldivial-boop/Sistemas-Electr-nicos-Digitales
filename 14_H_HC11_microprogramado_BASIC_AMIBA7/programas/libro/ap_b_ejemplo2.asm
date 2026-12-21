* ==========================================================================
*  Apéndice B, Ejemplo ilustrativo 2 (Savage & Vázquez) - versión para el monitor
*  Multiplica 5 x 7 con MUL (algoritmo de suma y corrimiento de la UPA,
*  sección 5.4.2) e intercambia D con IX.
*  Resultado esperado:  SWI ... X=0023   (D recibe el valor anterior de X)
* ==========================================================================
        ORG   $0200
INICIO  LDAA  #$05
        LDAB  #$07
        MUL                 ; D = $0023
        XGDX                ; X = $0023
        SWI
