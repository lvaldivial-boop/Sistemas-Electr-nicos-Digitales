; monitor.inc : lo que un programa del alumno necesita para correr bajo el
; monitor de la computadora 6502 (practica X). Se incluye al principio:
;         .include "monitor.inc"
;         .org $0300
;
; Mapa de memoria con el monitor:
;   $0000-$00EF  pagina cero libre para el programa
;   $00F0-$00FF  pagina cero del monitor (no usar)
;   $0100-$01FF  pila
;   $0200-$02FF  variables del monitor (no usar)
;   $0300-$3FFF  programa y datos del alumno (15.25 KB)
;   $7F80-$7F83  ACIA      $7FC0-$7FC3  VIA      $E000-$FFFF  ROM del monitor

; E/S (las mismas direcciones que la W65C816SXB)
ACIA_DATA   = $7F80
ACIA_STATUS = $7F81
ACIA_CMD    = $7F82
ACIA_CTRL   = $7F83
VIA_ORB     = $7FC0     ; puerto B: LED (el monitor deja DDRB = $FF)
VIA_ORA     = $7FC1     ; puerto A: switches (DDRA = $00)
VIA_DDRB    = $7FC2
VIA_DDRA    = $7FC3
VIA_T1CL    = $7FC4     ; T1: contador bajo (leerlo limpia la bandera de T1)
VIA_T1CH    = $7FC5     ; T1: escribir aqui carga el contador desde el latch y arranca
VIA_T1LL    = $7FC6     ; T1: latch bajo
VIA_T1LH    = $7FC7     ; T1: latch alto
VIA_ACR     = $7FCB     ; registro auxiliar: bit 6 = 1, T1 continuo
VIA_IFR     = $7FCD     ; banderas: bit 6 = T1 llego a 0, bit 7 = alguna habilitada
VIA_IER     = $7FCE     ; habilitacion: escribir $C0 habilita T1, $40 la quita

; Rutinas del monitor (tabla de saltos fija: no cambia entre versiones)
PUTC     = $FF00        ; envia A por la terminal. Conserva A, X, Y
GETC     = $FF03        ; espera una tecla y la deja en A. Conserva X, Y
TECLA    = $FF06        ; sin esperar: C = 1 y A = tecla si hay una; C = 0 si no
PRBYTE   = $FF09        ; imprime A en hexadecimal (2 cifras). Conserva A, X, Y
CRLF     = $FF0C        ; salto de linea. Conserva A, X, Y
PUTS     = $FF0F        ; imprime el texto terminado en 0 que esta en X (bajo), Y (alto)
PRDEC    = $FF12        ; imprime A en decimal sin signo (0 a 255). Conserva X, Y
PRDEC16  = $FF15        ; imprime X (bajo), Y (alto) en decimal (0 a 65535)
MONITOR  = $FF18        ; regresa al monitor (tambien basta con RTS si se entro con G)

; Vectores en RAM: el programa puede poner aqui su propia rutina de IRQ o NMI
VEC_IRQ  = $0290
VEC_NMI  = $0292
