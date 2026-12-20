* Ejemplo ilustrativo 2 del Apéndice B (Savage & Vázquez)
        ORG   $0001
        LDS   #$003F
INI     LDAA  #$05
        LDAB  #$07
        MUL               ; D = 5 * 7 = $0023
        XGDX              ; X = $0023
        BRA   INI

        ORG   $FFFE
        FDB   $0001
