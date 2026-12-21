; basic_sxb.s : BASIC para la W65C816SXB. Se carga en $0800 con sxb_carga.py
; y la terminal se abre en el mismo puerto del micro USB.
        .org $0800
        .include "basic65.s"
        .include "io_sxb.s"
PSTART: .byte 0
