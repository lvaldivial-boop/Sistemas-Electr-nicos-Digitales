; bus.s : ciclo infinito corto para seguir el bus en el modo PASO A PASO.
; G 0300, luego joystick abajo (aux) y un pulso de paso por ciclo de bus.
        .include "monitor.inc"
        .org $0300
bus:    lda #$55            ; 2 ciclos
        sta $0400           ; 4 ciclos
        inc $0400           ; 6 ciclos (lectura, modificacion, escritura)
        lda $0400           ; 4 ciclos
        sta VIA_ORB         ; 4 ciclos: los LED muestran 56
        jmp bus             ; 3 ciclos
