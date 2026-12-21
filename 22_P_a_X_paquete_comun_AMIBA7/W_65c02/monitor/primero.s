; primero.s : el primer programa, para escribirlo a mano en el monitor.
; Carga un numero, lo imprime en hexadecimal con la rutina PRBYTE del monitor
; y se detiene con BRK, que muestra los registros.
; En el monitor:  0300: A9 2A 20 09 FF 00     y luego  G 0300
        .include "monitor.inc"
        .org $0300
        lda #$2A            ; A9 2A
        jsr PRBYTE          ; 20 09 FF   imprime 2A
        brk                 ; 00         el monitor muestra los registros
