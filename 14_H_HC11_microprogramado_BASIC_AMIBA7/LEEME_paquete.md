# Computadora tipo 68HC11 en VHDL para la tarjeta Amiba 2

Traducción a VHDL de la computadora microprogramada del libro **"Diseño de
Microprocesadores"** (J. Savage y G. Vázquez, UNAM; capítulos 5 y 6 y Apéndice B),
un clon del **MC68HC11**, lista para armarse en la **Amiba 2 de INTESC**
(Spartan‑6 XC6SLX9‑2FTG256, reloj de 50 MHz, ISE 14.7).

> Se incluyen dos tarjetas: **AMIBA 7** (Spartan‑7 XC7S25, Vivado) en
> `vhdl/tarjeta_amiba7/` y **Amiba 2** (Spartan‑6, ISE) en `vhdl/tarjeta/`.
> La computadora es la misma; sólo cambia el nivel superior y las restricciones.

---

## 1. Estructura

```
vhdl/
  microprograma_pkg.vhd      ROM de microprograma, campos, Av   (GENERADO)
  programa_pkg.vhd           contenido de la memoria externa    (GENERADO)
  acumulador.vhd             ACCA / ACCB                         sec. 5.4.1, B.2.1
  registro_contador16.vhd    PC, SP, IX, IY, registro auxiliar   sec. 5.4.3, B.2.2
  registro_direcciones.vhd   registro de direcciones (CBD)       fig. 6.1
  registro_estados.vhd       CCR  S X H I N Z V C                sec. 5.6,  B.2.3
  upa.vhd                    UPA: UPA_in + ALU + UPA_out (Y,Q,contador) sec. 5.3, B.2.4
  camino_datos.vhd           "arquitectura_wire": buses y registros     B.2.5
  registro_instruccion.vhd   RI / ExtendedInstruction (opcode<<4)       B.3.2.1
  secuenciador.vhd           secuenciador (4 instrucciones)      cap. 4, B.3.2.2
  logica_seleccion.vhd       lógica de selección (Prueba, VF -> cc)     B.3.2.3
  memoria_microprograma.vhd  memoria de microprograma 4096 palabras     B.3.2.4
  ucc.vhd                    Unidad de Control de la Computadora        B.3.2
  uci.vhd                    Unidad de Control de Interrupciones        sec. 5.7, B.3.1
  cpu_hc11.vhd               microprocesador ("module_wire")            B.4.1
  memoria_externa.vhd        RAM de programa y datos (4 KB)             B.4.2
  puertos_es.vhd             puertos de E/S mapeados en memoria
  lcd_hd44780.vhd            controlador del LCD 2x16 (módulo externo, puerto P5)
  sci.vhd                    puerto serie (SCI tipo 68HC11) hacia la PC / PuTTY
  computadora.vhd            CPU + memoria + E/S ("proto_wire")         B.4.3
  tarjeta/
    top_amiba2.vhd           nivel superior para la Amiba 2
    control_reloj.vhd        modos RÁPIDO / LENTO / PASO a paso
    antirrebote.vhd          filtro de botones
    display7seg.vhd          8 displays multiplexados
    amiba2.ucf               asignación de pines
  tarjeta_amiba7/
    top_amiba7.vhd           nivel superior para la AMIBA 7 (usa antirrebote y
                             control_reloj de tarjeta/)
    display4x7seg.vhd        4 displays multiplexados
    amiba7.xdc               asignación de pines (Vivado)
  sim/
    tb_computadora.vhd       banco de pruebas (ISim/ModelSim/GHDL)
herramientas/
  microcodigo.py             microensamblador: escribe las cartas ASM y genera la ROM
  ensamblador.py             ensamblador 68HC11 (.asm -> programa_pkg.vhd)
  simulador.py               simulador ciclo a ciclo + emulador de referencia
  pruebas.py                 pruebas del microprograma
  isa.py                     tabla de instrucciones
programas/
  monitor.asm                programa cargado por defecto: monitor para PuTTY
  ejemplo_usuario.asm        programa de ejemplo para cargar con el monitor (.s19)
  basic.asm                  intérprete BASIC ($1100), incluido en la memoria con el monitor
  cuadratica.bas             ecuación cuadrática en BASIC (se pega en PuTTY y RUN)
  cuadratica.asm             la misma, traducida a ensamblador (cargar .s19 y G 0100)
  primos.bas, tabla.bas      más ejemplos en BASIC
  demo_lcd.asm               demo de LEDs, display, IRQ y LCD (sin monitor)
  demo_amiba.asm             demo sin LCD
  ejemplo_libro1.asm, ejemplo_libro2.asm   ejemplos del Apéndice B tal como en el libro
                             (imagen completa con vector de reset; NO se cargan con el monitor)
  libro/                     ejemplos del libro adaptados para cargarse con el monitor
                             (ORG $0200, terminan con SWI):
    ap_b_ejemplo1.asm        Ap. B ej. 1: ABA, STAA, JSR/RTS, ASLA, SUBA  -> A=EA, [$032D]=B5 [$032E]=EA
    ap_b_ejemplo2.asm        Ap. B ej. 2: MUL 5x7 y XGDX                  -> X=0023
    cap7_secuencia.asm       7.3.8 ldaa/ldab/inx/staa                     -> A=80 B=40 X=2233, LEDs=$80
    cap7_dependencias.asm    7.4 dependencias de datos (aba, abx, anda, oraa, staa) -> A=FF, LEDs=$FF
    cap7_salto.asm           7.6 riesgo por salto (bmi)                   -> A=10 B=80, LEDs=$80
    cap7_interrupciones.asm  7.7 / 6.3.11 IRQ con pseudo-vector: cuenta pulsos del joystick
doc/microprograma.lst        listado completo de la memoria de microprograma
```

## 2. Arquitectura (Figura 6.1)

```
          ┌─────────────── UCC ────────────────┐      ┌──── UCI ────┐
 bus bajo │ RI ──Am──┐                         │ INT  │ IRQ  XIRQ   │
 ────────►│ (op<<4)  ▼                         │◄─────│ FF S-R      │
          │      SECUENCIADOR ──P──► MEMORIA DE│  Av  │ máscaras I,X│
          │  Liga ─►  ▲   ▲         MICROPROG. │◄─────│             │
          │           │   cc        (4096 x 92)│      └─────────────┘
          │  LÓGICA DE SELECCIÓN ◄── Prueba,VF │
          └──────────────┬─────────────────────┘
                         │ líneas de control (t_control)
   ┌─────────────────────▼──────────────────────────────────────────┐
   │  bus de datos interno 16 bits (FTE)    bus de direcciones (FDIR)│
   │   ACCA ACCB  UPA(Y,Q,cont)  CCR   IX IY SP PC RA   REG. DIREC.  │──► bus de direcciones
   │   buffer de datos (BD: parte alta/baja) ◄────────────────────────│◄─► bus de datos externo
   └──────────────────────────────────────────────────────────────────┘
```

Cada instrucción es un algoritmo de máquina de estados escrito en
`herramientas/microcodigo.py` con el mismo estilo del libro:

* **fetch (002)**: Reg.Dir ← PC
* **fetch1 (003)**: lee el código, PC ← PC+1, salto de transformación a `opcode<<4`
* micro‑operaciones de la instrucción
* penúltimo estado: `Instr=3, Prueba=9 (INT), VF=1` → si hay interrupción salta a **Av**
* último estado: `Instr=1, Prueba=0, VF=0, Liga=003` y Reg.Dir ← PC (nuevo fetch)

Ejemplo (listado `doc/microprograma.lst`), **LDAA #dato** (opcode 86):
```
860   CBD=1                               Reg.Dir <- PC
861   AS=1 FTE=MEM CPC=inc CA=carga       A <- memoria, PC++, N Z V
      FN=bus7 FZ=bus8 FV=0  INSTR=3 PRUEBA=9 VF=1   (revisa interrupciones)
862   CBD=1 INSTR=1 LIGA=003              fetch y salto a fetch1
```

### Micropalabra (91 bits, 92 en la ROM)

| campo | bits | función |
|---|---|---|
| LIGA | 12 | dirección de salto |
| INSTR | 2 | 00 continúa, 01 salto condicional, 10 transformación, 11 salto a interrupción |
| PRUEBA, VF | 4+1 | 0 Qx, 1 C, 2 V, 3 Z, 4 N, 5 C+Z, 6 V⊕N, 7 Z+(V⊕N), 8 D7, 9 INT, A Qo, B FC |
| FTE | 4 | fuente del bus de datos: 0, A, B, D, X, Y, SP, PC, RA, MEM, UPA, UPA‑alta, CCR, Q, MEM con signo |
| FDIR, VEC | 3+4 | fuente del bus de direcciones: PC, X, Y, SP, RA, $FFFx |
| CBD, AS, ESC, BD | 4 | registro de direcciones, memoria, escritura, parte alta/baja del buffer |
| CPC CSP CX CY CRA | 5×3 | registros contadores: mantiene, inc, dec, carga baja/alta/16, borra, suma |
| CA, CB | 2×2 | acumuladores: carga parte baja/alta del bus |
| PAG2, UCI | 1+2 | prefijo $18; borra peticiones IRQ/XIRQ |
| USEL UOP SELMUX HAB UQ UCNT | 15 | UPA: operandos (11 combinaciones, incluye Q y la parte alta del bus), operación, acarreo, guarda, corrimiento Q, contador |
| FC FV FZ FN FH FI FX FS | 20 | registro de estados (fuente de cada bandera) |

## 3. Instrucciones (129 mnemónicos, 236 códigos)

Todas las del libro (INX, INY, INS, LDAA, LDAB, SUBA, BRA, XGDX, BEQ, JSR, RTS, MUL,
STAA, LDS, ASLA, ABA, RTI e interrupciones) más:

* ALU 8 bits en modos inmediato, directo, extendido e indexado (X):
  ADD ADC SUB SBC CMP AND BIT EOR ORA LDA STA (A y B)
* 16 bits: LDD STD LDX STX LDS STS LDY STY, **ADDD SUBD CPX** (inmediato, directo,
  indexado, extendido), **CPY** (inmediato, directo, extendido), **LSRD ASLD**
* **IDIV**: división de 16 bits (X ← D / X, D ← residuo), microprogramada como división
  con restauración de 16 pasos usando el contador de la UPA, igual que MUL
* Lectura‑modificación‑escritura (A, B, memoria ext./indexada):
  NEG COM LSR ROR ASR ASL ROL DEC INC TST CLR
* Saltos: los 16 Bcc, BSR, JMP, JSR
* Inherentes: NOP TAP TPA INX DEX INY DEY CLC SEC CLI SEI CLV SEV SBA CBA TAB TBA
  TSX TSY TXS TYS INS DES PSHA PSHB PSHX PSHY PULA PULB PULX PULY RTS RTI ABX ABY
  MUL SWI XGDX XGDY
* Interrupciones IRQ y XIRQ con apilado completo del 68HC11 (PC, Y, X, A, B, CCR),
  SWI y trampa de opcode ilegal.

No implementadas: modos indexados con Y, CPD, BSET/BCLR/BRSET/BRCLR, FDIV, DAA, WAI,
STOP y los periféricos internos del 68HC11.

## 4. Mapa de memoria

| dirección | uso |
|---|---|
| $0000‑$7FFF | RAM de **32 KB** (se repite en $8000‑$FFFF). Con el monitor: $0000‑$00FF variables y pila del monitor, **$0100‑$09FF y $1100‑$7FEF programas del usuario**, $0A00‑$0FFF monitor |
| $1000 | PORTA → LEDs |
| $1003 | PORTC ← switches |
| $1004 / $1005 | DISPB / DISPH → display (dígitos 0‑3) |
| $100E / $100F | TCNT, contador libre de 16 bits |
| $1010 | LCDC: escritura = comando del LCD · lectura = estado (bit 7 = ocupado) |
| $1011 | LCDD: escritura = carácter en la posición del cursor |
| $102B‑$102F | SCI: BAUD, SCCR1, SCCR2, SCSR (bit 7 TDRE, bit 5 RDRF, bit 3 OR), SCDR |
| $FFF2 IRQ, $FFF4 XIRQ, $FFF6 SWI, $FFF8 ilegal, $FFFE RESET | vectores (= $7FF2…$7FFF) |

## 5. Uso en la AMIBA 7 (Spartan‑7 XC7S25‑CSGA225‑1)

| control | pin | función |
|---|---|---|
| joystick centro (PB5) | J12 | reset de la computadora |
| joystick arriba (PB1) | K13 | IRQ |
| joystick abajo (PB3) | K15 | XIRQ |
| joystick izquierda (PB2) | K14 | modo: RÁPIDO → LENTO → PASO |
| joystick derecha (PB4) | J15 | en modo PASO ejecuta una instrucción |
| SW1‑SW8 | B13 B15 E12 E11 F15 G15 G13 F11 | PORTC bits 0‑7 |
| LED1‑LED8 | A12 B14 C13 D11 G12 F14 G14 H13 | PORTA bits 0‑7 |
| display 4 dígitos | seg R13 R12 N13 R14 M13 P12 P14 N12 · DP1‑4 P15 N15 M15 L15 | RÁPIDO: DISPH:DISPB · LENTO/PASO: PC · punto DP4 = PASO, DP3 = LENTO |
| matriz 5×5, fila 1 | filas R9…R7, columnas P10…N7 | banderas H N Z V C del CCR |
| reloj 50 MHz | M9 | |

| puerto serie (FT2232 canal B) | RXD del FPGA R11 · TXD del FPGA N11 | PuTTY 9600 8N1 |
| LCD 2x16 (puerto P5) | RS H11 · RW H12 · E G11 · D0‑D7 E13 E14 E15 D12 D15 D13 C14 C15 | monitor: línea 1 "MONITOR HC11 SCI", línea 2 = lo que se teclea |

El botón RESET de la tarjeta reconfigura el FPGA desde la FLASH (borra el estado);
para reiniciar sólo la computadora use el centro del joystick.

### Uso desde la PC con PuTTY (monitor)

El programa cargado por defecto es `programas/monitor.asm`: un monitor al estilo del
BUFFALO de Motorola que corre en el 68HC11 y se maneja desde PuTTY.

1. Conecte la AMIBA 7 por USB. En el Administrador de dispositivos aparecen dos
   puertos del FT2232; el de la SCI es el **canal B** (normalmente el COM de número
   mayor; el canal A lo usa INTegra).
2. PuTTY → *Connection type: Serial*, *Serial line*: COMx, *Speed*: **9600**.
   En *Connection → Serial*: 8 bits, 1 stop, paridad *None*, control de flujo *None*.
3. *Open* y presione el centro del joystick (reset): aparece
   `Monitor HC11 - AMIBA 7 (Savage/Vazquez)` y el indicador `>`.

| comando | acción |
|---|---|
| `H` o `?` | ayuda |
| `D 0200` | muestra 64 bytes desde $0200 (`D` solo continúa) |
| `M 0200` | modifica memoria: muestra `0200 xx`; teclee un byte hex + Enter para cambiarlo, sólo Enter para avanzar, `.` + Enter para terminar |
| `G 0100` | ejecuta el programa en $0100 (con JSR). Regresa con `RTS` ("Fin del programa") o con `SWI` (muestra PC, A, B, X, Y, CCR y SP) |
| `B` | entra al intérprete **BASIC** (ver abajo) |
| `L` | carga un archivo S19: escriba `L`, Enter, y pegue el contenido del `.s19` (clic derecho en PuTTY). Imprime un `.` por registro y `Carga OK` |

Las letras pueden ser minúsculas y el retroceso funciona. Los LEDs muestran el
código del último carácter recibido y la línea 2 del LCD repite lo que se teclea.

**Cargar un programa propio**
```
cd herramientas
python3 ensamblador.py ../programas/ejemplo_usuario.asm     # genera ejemplo_usuario.s19
```
En PuTTY: `L`, pegue `ejemplo_usuario.s19`, después `G 0100`.
Reglas para los programas de usuario: ORG entre $0100 y $09FF, no definir vectores
(`ORG $FFxx`), y usar las rutinas del monitor por su tabla de saltos:

| dirección | rutina | | dirección | rutina |
|---|---|---|---|---|
| $0A00 | regresar al monitor | | $0A0C | OUTHEX (A en hex) |
| $0A03 | OUTCH (A → PuTTY) | | $0A0F | CRLF |
| $0A06 | INCH (espera tecla → A) | | $0A12 | LCDCMD (A → comando LCD) |
| $0A09 | OUTSTR (X → cadena con 0) | | $0A15 | LCDCHR (A → carácter LCD) |

Para interrupciones, escriba la dirección de su rutina (que termine en RTI) en los
pseudo‑vectores **$0040 (IRQ)** y **$0042 (XIRQ)** y habilítelas con `CLI` / `TAP`.

La SCI tiene una FIFO de recepción de 16 bytes para que el pegado no pierda datos.
Si PuTTY no muestra nada, intercambie R11 y N11 en `amiba7.xdc` (el manual nombra
las señales desde el lado del FTDI). Para otra velocidad cambie el genérico `BAUD`
de `top_amiba7` y la de PuTTY.

### Intérprete BASIC

La memoria del FPGA trae, junto con el monitor, un intérprete BASIC propio
(`programas/basic.asm`, en $1100). En PuTTY escriba `B` en el monitor:

```
HC11 BASIC - AMIBA 7   (numeros con 2 decimales)
OK
PRINT SQR(2)*10
 14.1
OK
```

Para correr un programa `.bas`: escriba `NEW`, abra el archivo en el Bloc de notas,
cópielo, péguelo en PuTTY con clic derecho y escriba `RUN`. Por ejemplo con
`cuadratica.bas`:
```
RUN
SOLUCION DE A*X^2 + B*X + C = 0
A? 2
B? 3
C? -5
DISCRIMINANTE = 49
DOS RAICES REALES
X1= 1
X2=-2.5
OTRA ECUACION (S/N)? N
OK
```

| | |
|---|---|
| comandos | `RUN`  `LIST`  `NEW`  `BYE` (regresa al monitor); `nnn texto` agrega o reemplaza la línea, `nnn` sola la borra |
| instrucciones | `PRINT` (o `?`)  `INPUT ["texto";] var[,var]`  `LET`  `IF cond THEN línea/instrucción`  `GOTO`  `GOSUB`  `RETURN`  `FOR v=a TO b [STEP c]`  `NEXT [v]`  `END`  `STOP`  `REM`; varias por línea con `:` |
| expresiones | `+ - * / ^` (exponente entero), paréntesis, `= <> < > <= >=` (dan 1 o 0), `SQR() ABS() INT()` |
| variables | numéricas `A`…`Z` y `A0`…`Z9`; cadenas `A$`…`Z$` (15 caracteres), se comparan con `=` y `<>` |
| números | enteros de 32 bits en **centésimas**: 2 decimales, de −21 474 836.47 a 21 474 836.47 (constantes hasta 2 000 000); `*` y `/` redondean a la centésima |
| `PRINT` | `;` junta, `,` salta a la columna siguiente de 14; los números positivos llevan un espacio antes y todos uno después, como en el BASIC de Microsoft |
| `Ctrl‑C` | detiene el programa (`?INTERRUMPIDO EN nnn`) |
| memoria | unos 19 KB para el programa ($2391‑$6EFF) |

Diferencias con un BASIC clásico: no hay punto flotante (2 decimales fijos), `FOR`
ejecuta el cuerpo al menos una vez, no hay `DATA/READ`, arreglos ni funciones de
cadena. Las palabras clave y variables se escriben en mayúsculas (lo que se teclea en
minúsculas se convierte, salvo dentro de comillas).

### Pantalla LCD 2x16 (módulo externo en P5)

Conecte el LCD (HD44780 o compatible, 16 terminales) al puerto **P5**: el contraste
se ajusta con el potenciómetro de la tarjeta. El controlador `lcd_hd44780.vhd`:

* inicializa el LCD solo al salir del reset (40 ms; 8 bits, 2 líneas, sin cursor);
* por cada escritura del programa genera el pulso **E** y espera el tiempo de la
  instrucción (50 µs, 2 ms para borrar/inicio); mientras tanto `$1010` bit 7 = 1;
* mantiene **RW = 0**: el LCD (de 5 V) nunca maneja el bus, así que no llegan 5 V al FPGA.

Uso desde ensamblador (ver `programas/demo_lcd.asm` o las rutinas del monitor):
```
LCDESP  PSHB
LCDE1   LDAB  $1010     ; bit 7 = ocupado
        BMI   LCDE1
        PULB
        RTS
LCDCMD  JSR   LCDESP    ; A = comando: $01 borrar, $80+col línea 1, $C0+col línea 2
        STAA  $1010
        RTS
LCDCHR  JSR   LCDESP    ; A = carácter ASCII
        STAA  $1011
        RTS
```
Las escrituras hechas mientras el LCD está ocupado se ignoran, por eso siempre se
espera antes de escribir. El ensamblador acepta `FCC "texto"` para las cadenas.

### Armado en Vivado

1. **Create Project** → RTL Project → parte **xc7s25csga225‑1**.
2. *Add Sources*: todos los `.vhd` de `vhdl/`, `vhdl/tarjeta/antirrebote.vhd`,
   `vhdl/tarjeta/control_reloj.vhd` y los de `vhdl/tarjeta_amiba7/`.
   No agregue `top_amiba2.vhd` ni `display7seg.vhd` (o márquelos *Disable*).
3. *Add Constraints*: `vhdl/tarjeta_amiba7/amiba7.xdc`.
4. Top: `top_amiba7` → *Generate Bitstream*.
5. Cargue el `.bit` con **INTegra** (a la FPGA o a la FLASH para que arranque solo).
6. Simulación: agregue `vhdl/sim/tb_computadora.vhd` como *Simulation Source*, póngalo
   como top de simulación y corra **10 ms** en el simulador de Vivado. El banco hace de
   PuTTY: recibe la bienvenida, teclea `M 0200`, `A5`, `.` y `D 0200` y comprueba la
   respuesta (usa `CLK_HZ = 1 MHz` para que el LCD y la SCI vayan 50 veces más rápido).

Recursos: la ROM de microprograma usa ~11 RAMB36 y la RAM de 32 KB otros 8, de los 45
del XC7S25. Si el reporte
de tiempos marca rutas fallidas dentro de `u_comp`, descomente el `set_multicycle_path`
del `.xdc` (la computadora avanza cada 2 ciclos con `DIV_RAPIDO = 2`).

## 5b. Uso en la Amiba 2 (Spartan‑6)

| control | función |
|---|---|
| PB1 | reset |
| PB2 / PB3 | IRQ / XIRQ |
| PB4 | modo: RÁPIDO (25 M microciclos/s) → LENTO (10/s) → PASO |
| PB5 | en modo PASO ejecuta una instrucción completa |
| S1‑S8 | PORTC |
| D1‑D8 | PORTA (color verde) |
| display | izquierda: PC · derecha: DISPH:DISPB · punto 0 = PASO, punto 1 = LENTO |

Con el programa de demostración: los LEDs copian los switches, DISPB cuenta
(de 10 en 10 si S8 está arriba, usando MUL), DISPH cuenta las IRQ y XIRQ borra todo.

## 6. Armado en ISE 14.7

> La RAM de 32 KB no cabe en el XC6SLX9 de la Amiba 2 junto con la ROM de
> microprograma. Para esa tarjeta regenere la memoria con 4 KB:
> `python3 ensamblador.py ../programas/monitor.asm -o ../vhdl/programa_pkg.vhd --tam 4096`


1. **New Project** → Family *Spartan6*, Device *XC6SLX9*, Package *FTG256*, Speed *‑2*,
   lenguaje VHDL.
2. Agregue todos los `.vhd` de `vhdl/` y `vhdl/tarjeta/` y el archivo `vhdl/tarjeta/amiba2.ucf`.
   (Los paquetes `microprograma_pkg.vhd` y `programa_pkg.vhd` deben compilarse primero; ISE lo resuelve solo.)
3. Top: `top_amiba2`. Ejecute *Generate Programming File*.
4. Cargue el `.bit` con el software INTegra de INTESC (o iMPACT).
5. Simulación (opcional): agregue `vhdl/sim/tb_computadora.vhd` en la vista *Simulation*
   y corra 10 ms; los `assert` reportan cualquier falla.

**Verifique los pines** de `amiba2.ucf` contra el manual de su revisión de tarjeta y, si
algo enciende al revés, cambie los genéricos `LED_ACTIVO_BAJO`, `SEG_ACTIVO_BAJO`,
`AN_ACTIVO_BAJO` en `top_amiba2.vhd`.

Recursos esperados: la ROM de microprograma ocupa ~23 de los 32 BRAM del XC6SLX9 (con
`rom_style = "block"`). Si prefiere ahorrar BRAM, cámbielo a `"distributed"` en
`memoria_microprograma.vhd`. Todos los registros usan habilitación `ce`, así que con
`DIV_RAPIDO = 2` cada microciclo dispone de 40 ns aunque el reloj sea de 50 MHz;
el reporte de tiempos puede marcar rutas de 20 ns que en la práctica son multiciclo.

## 7. Cambiar el programa

```
cd herramientas
python3 ensamblador.py ../programas/mi_programa.asm -o ../vhdl/programa_pkg.vhd
```
y vuelva a sintetizar (con el monitor normalmente basta cargar el `.s19` desde PuTTY).
La memoria por omisión es el monitor más el BASIC; si modifica alguno, regenérela con
```
python3 ensamblador.py ../programas/monitor.asm ../programas/basic.asm -o ../vhdl/programa_pkg.vhd
``` El ensamblador genera además `.lst` y `.hex`. Sintaxis: `#dato`
inmediato, `dir` extendido, `<dir` directo, `desp,X` indexado; directivas ORG, EQU,
FCB, FDB, FCC, RMB, INCLUDE. Ponga siempre el vector de reset con `ORG $FFFE / FDB inicio`.

## 8. Cambiar o ampliar el microprograma

Edite las microrrutinas en `herramientas/microcodigo.py` (y la tabla `isa.py` si es una
instrucción nueva), luego:
```
python3 microcodigo.py      # regenera vhdl/microprograma_pkg.vhd y doc/microprograma.lst
python3 pruebas.py          # verifica contra el emulador de referencia
```

## 9. Verificación realizada

`pruebas.py` ejecuta el microprograma en un modelo ciclo a ciclo idéntico al VHDL y lo
compara, instrucción por instrucción (registros, CCR y memoria), contra un emulador
independiente del 68HC11:
* ejemplos ilustrativos 1 y 2 del Apéndice B ([$2D]=$B5, [$2E]=$EA; X=$0023); el
  ensamblador produce exactamente el mismo contenido de memoria que el `.mif` del libro;
* programa de control de flujo (Bcc, JSR/BSR/RTS, JMP indexado, MUL, SWI/RTI, TAP);
* IRQ y XIRQ (incluida XIRQ anidada dentro de IRQ);
* 40 programas aleatorios (~12 000 instrucciones) con todos los modos;
* 600 casos de IDIV, ADDD, SUBD, CPX, CPY, LSRD y ASLD con valores extremos
  (divisor 0, divisor ≥ $8000, $7FFF/$8000/$FFFF) y aleatorios;
* el monitor con una terminal simulada: H, M, D, carga de un S19, G con regreso por
  RTS y por SWI, retroceso, comando inválido y LCD;
* el intérprete BASIC (`prueba_basic.py`): modo directo, aritmética y errores,
  FOR/NEXT anidados, GOSUB, INPUT, cadenas, edición y LIST, Ctrl‑C, `primos.bas`,
  `tabla.bas` y `cuadratica.bas` (también en la microarquitectura completa);
* el programa de demostración con E/S y el de LCD (con un modelo del LCD que verifica
  el texto de ambas líneas y que ninguna escritura llegue con el LCD ocupado).

El VHDL **no se compiló** en este entorno (no hay simulador VHDL disponible): compílelo y
corra `tb_computadora.vhd` en ISim como primer paso.

## 10. Diferencias respecto al libro

* Los buses de tres estados se implantan con multiplexores (el Apéndice B ya separa los
  buses bidireccionales) y los latches con flip‑flops.
* La memoria de microprograma es una ROM síncrona direccionada con el estado
  siguiente; la memoria externa es una BRAM de doble puerto leída con la dirección
  siguiente. Ambas equivalen a la lectura asíncrona del libro sin ciclos extra.
* El formato de la micropalabra es propio (el libro no imprime la tabla completa),
  pero conserva sus campos: Liga, Instr, Prueba, VF, control de cada registro, UPA, CCR, AS, R/W, BD.
* Saltos relativos y direcciones indexadas se calculan con un sumador en el registro
  auxiliar (en el libro BRA usa la UPA en dos pasos). MUL sí usa el algoritmo de suma y
  corrimiento del libro con el registro Q y el contador de la UPA.
* El reset carga el PC del vector $FFFE, y las interrupciones usan vectores en memoria
  y el apilado del 68HC11 (en el libro las rutinas Av son arbitrarias).
* Las instrucciones de página 2 ($18 xx) ocupan las ranuras de los opcodes no usados
  $03, $12‑$15, $19, $1A, $1C‑$1F, $3E, $41, $42, $45, $4B; esos códigos no deben
  usarse en página 1.
