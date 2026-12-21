; vectores.s : vectores de NMI, RESET e IRQ (solo para la ROM del FPGA)
        .org $FFFA
        .word inicio, inicio, inicio
