* Ejemplo ilustrativo 1 del Apéndice B (Savage & Vázquez)
* Memoria de 64 bytes en el libro; aquí la RAM es de 1 KB (espejo en 64 KB).
        ORG   $0001
        LDS   #$003F      ; apuntador de pila
INI     LDAA  #$36
        LDAB  #$7F
        ABA               ; A = A + B = $B5
        STAA  $002D
        JSR   SUB1
        SUBA  $002F       ; A = $6A - $80 = $EA
        STAA  $002E
        BRA   INI
SUB1    ASLA              ; A = $6A
        RTS

        ORG   $002F
        FCB   $80

        ORG   $FFFE       ; vector de reset (espejo en $3FE)
        FDB   $0001
