# SAP-1 en VHDL para AMIBA 7 (INTESC)

Implementación de la computadora **SAP-1** de Malvino & Brown, *Digital Computer Electronics*, capítulo 10, para la tarjeta **AMIBA 7** (Spartan-7 XC7S25-1CSGA225, oscilador de 50 MHz).

## Archivos

| Archivo | Bloque del libro |
|---|---|
| `src/program_counter.vhd` | Contador de programa (PC), 4 bits |
| `src/mar.vhd` | Registro de direcciones de memoria (MAR) |
| `src/ram16x8.vhd` | RAM de 16 x 8 (precargada con el programa de ejemplo) |
| `src/instruction_register.vhd` | Registro de instrucción (IR) |
| `src/controller_sequencer.vhd` | Controlador-secuenciador: contador en anillo T1–T6 y matriz de control |
| `src/register8.vhd` | Acumulador A, registro B y registro de salida |
| `src/adder_subtractor.vhd` | Sumador-restador en complemento a 2 |
| `src/sap1_core.vhd` | Interconexión con el bus W |
| `src/clock_gen.vhd` | Reloj automático o paso a paso |
| `src/debounce.vhd` | Antirrebote de los botones |
| `src/display7seg.vhd` | Multiplexado de los 4 displays |
| `src/uart_rx.vhd`, `src/uart_tx.vhd`, `src/fifo8.vhd` | UART 115200 8N1 con FIFO de 256 bytes |
| `src/serial_monitor.vhd` | Monitor para PuTTY: ensamblador de una línea, listado y control de la CPU |
| `src/lcd_hd44780.vhd` | Controlador de la LCD 16x2, 8 bits (puerto P5 de la Amiba7) |
| `src/lcd_hd44780_4bit.vhd` | Controlador de la LCD 16x2, 4 bits (LCD Keypad Shield en la C5G) |
| `src/sap1_util_pkg.vhd` | Funciones ASCII, mnemónicos y BCD |
| `src/w_bus_mux.vhd` | Bus W (multiplexor en lugar de buffers de tres estados) |
| `src/halt_gate.vhd` | Detiene el reloj con HLT y avisa cuando se ejecuta OUT |
| `src/buttons5.vhd` | 5 botones con antirrebote (generic `ACTIVE_LOW`) |
| `src/panel_ctrl.vhd` | Panel: modos, programación manual, LEDs, displays y textos de la LCD |
| `src/sap1_amiba7_top.vhd` | **Top** para la Amiba7 (VHDL estructural) |
| `src/hex4_direct.vhd`, `src/status_leds.vhd` | Displays sin multiplexar y LEDs de estado (C5G) |
| `quartus/` | **Esquemáticos de Quartus para la Cyclone V GX Starter Kit** (versión de bloques) |
| `src/ttl/`, `quartus/ttl/` | **Versión con chips TTL 74xx** como en las Figs. 10-12 a 10-15 |
| `constraints/amiba7_sap1.xdc` | Pines de la AMIBA 7 (manual Rev B) |
| `sim/tb_sap1_core.vhd` | Banco de prueba del núcleo (verifica OUT = 38H) |
| `sim/tb_top_serial.vhd` | Banco de prueba completo: carga un programa por UART y verifica OUT = 09H |
| `create_project.tcl` | Crea el proyecto en Vivado y genera el .bit |

## Palabra de control (igual que en el libro)

`CON = Cp Ep Lm' CE' Li' Ei' La' Ea Su Eu Lb' Lo'`

| Estado | LDA | ADD | SUB | OUT |
|---|---|---|---|---|
| T1 | 5E3H | 5E3H | 5E3H | 5E3H |
| T2 | BE3H | BE3H | BE3H | BE3H |
| T3 | 263H | 263H | 263H | 263H |
| T4 | 1A3H | 1A3H | 1A3H | 3F2H |
| T5 | 2C3H | 2E1H | 2E1H | 3E3H |
| T6 | 3E3H | 3C7H | 3CFH | 3E3H |

Opcodes: LDA = 0000, ADD = 0001, SUB = 0010, OUT = 1110, HLT = 1111. La instrucción HLT detiene el reloj en T4.

**Notas de implementación:**
- El bus W de tres estados se implementa como un multiplexor, porque los FPGA no tienen buffers de tres estados internos.
- El flanco positivo y el negativo del reloj SAP-1 se implementan como pulsos de habilitación (`en_r`, `en_f`) sobre el reloj de 50 MHz. Así el diseño es totalmente síncrono.

## Programa precargado (ejemplo del cap. 10)

```
0H  LDA 9H   09H        9H  10H (16)
1H  ADD AH   1AH        AH  14H (20)
2H  ADD BH   1BH        BH  18H (24)
3H  SUB CH   2CH        CH  04H (4)
4H  OUT      E0H
5H  HLT      F0H
```
Resultado: 16 + 20 + 24 − 4 = 56 = **38H**. En los LEDs aparece `00111000`.

## Uso en la tarjeta

| Control | Modo RUN | Modo PROG |
|---|---|---|
| SW1–SW8 | — | dato a escribir (SW1 = MSB) |
| PB1 | CLR (reinicio) | — |
| PB2 | un pulso de reloj (en paso a paso) | siguiente dirección |
| PB3 | alterna automático / paso a paso | — |
| PB4 | — | escribe el dato y avanza la dirección |
| PB5 | cambiar a PROG | volver a RUN (la CPU arranca desde 0) |

- **Displays en RUN:** `[PC] [T1..T6 / H] [OUT alto] [OUT bajo]`. El punto de DP1 parpadea con el reloj y el punto de DP4 indica que el reloj automático está activo.
- **Displays en PROG:** `[dirección] [P] [contenido de la RAM]`. Los LEDs muestran el valor de los switches.
- Al encender, la tarjeta arranca en RUN con reloj automático a 2 Hz (se cambia con el generic `CPU_HZ`).

## Programar desde PuTTY

**Configuración de PuTTY:** *Connection type* = **Serial**; puerto = el **segundo** COM que crea la Amiba7 (el FT2232H crea dos; el primero es el que usa INTegra para programar); velocidad **115200**, 8 bits, sin paridad, 1 bit de paro; *Flow control* = **None**. En *Terminal*, deje *Local echo* en "Force off", porque la tarjeta ya hace eco de lo que escribe.

Al encender aparece la ayuda y el indicador `> `. Cada línea termina con Enter. No importa si escribe en mayúsculas o minúsculas.

| Escriba | Efecto |
|---|---|
| `0 LDA 9` | RAM[0] = 09H. Formato: dirección (hex), mnemónico y operando (hex) |
| `4 OUT` · `5 HLT` | instrucciones sin operando (E0H, F0H) |
| `9 10` · `9 10h` · `9: 10` | escribe un dato hexadecimal |
| `L` | lista los 16 bytes de la RAM con el desensamblado |
| `R` | CLR y ejecuta a 2 Hz (para seguirlo en la LCD) |
| `G` | CLR y ejecuta rápido (1 kHz) |
| `S` | un pulso de reloj (pasa a paso a paso) |
| `X` | CLR y detiene |
| `H` o `?` | ayuda |

Al escribir en la RAM, la CPU se detiene; para correr el programa nuevo escriba `R` o `G`. Al ejecutar `OUT`, la tarjeta envía `OUT = 38h (056)` y, al llegar a `HLT`, envía `HLT - programa terminado`.

También puede **pegar un programa completo** (clic derecho en PuTTY). La FIFO guarda lo que llega mientras la tarjeta responde. Ejemplo:

```
0 LDA 9
1 ADD A
2 ADD B
3 SUB C
4 OUT
5 HLT
9 05
A 03
B 02
C 01
G
```
Resultado: `OUT = 09h (009)`.

## LCD 16x2 (puerto P5)

```
Modo RUN             Modo PROG (botones)
PC:6 T4 IR:HLT       PROG 3:2C SUB C
OUT=38h 056 HLT      SW:00111000 =38
```
- **Línea 1 en RUN:** PC, estado T y la instrucción del IR desensamblada.
- **Línea 2 en RUN:** salida en hexadecimal y en decimal, y el estado: `RUN` (2 Hz), `RAP` (rápido), `PAS` (paso a paso) o `HLT`.
- Ajuste el **potenciómetro de contraste** si no ve caracteres.
- La LCD se alimenta a 5 V y el FPGA la maneja con 3.3 V. Esto funciona con las LCD HD44780 comunes porque RW se mantiene en 0 y la LCD nunca envía datos al FPGA.

## Versión esquemática para Cyclone V GX Starter Kit (Quartus)

Quartus no usa `.sch`: sus esquemáticos son **`.bdf`** y los símbolos **`.bsf`**. Carpeta `quartus/`:

| Archivo | Contenido |
|---|---|
| `sap1_core.bdf` | **Esquemático del SAP-1** (Fig. 10-1): PC, MAR, RAM, IR, controlador-secuenciador, A, sumador-restador, B, salida, bus W, compuerta HLT |
| `sap1_c5g_top.bdf` | Top para la tarjeta: SAP-1 + reloj + botones + panel + UART/PuTTY + HEX + LEDs + LCD shield de 4 bits |
| `*.bsf` | Un símbolo por bloque |
| `sap1_c5g.qpf / .qsf / .sdc` | Proyecto para **5CGXFC5C6F27C7** con todos los pines (C5G User Manual) |
| `*_preview.png` | Imagen de cada esquemático |
| `gen_bdf.py` | Regenera los `.bdf`/`.bsf` |

Las conexiones son **por nombre** (cables con la misma etiqueta están unidos). La palabra de control es el bus `con[11..0]`: `con[11]`=Cp, `con[10]`=Ep … `con[0]`=Lo'.

### Controles en la C5G

| Tarjeta | Función |
|---|---|
| SW7..SW0 | dato para programar (SW7 = MSB) |
| CPU_RESET_n | CLR |
| KEY0 | paso de reloj / siguiente dirección (PROG) |
| KEY1 | automático ↔ paso a paso |
| KEY2 | escribir dato (PROG) |
| KEY3 | RUN ↔ PROG |
| LEDR7..0 | registro de salida |
| LEDG5..0 / LEDG6 / LEDG7 | T6..T1 / reloj / HLT |
| HEX3 HEX2 HEX1 HEX0 | [PC] [T o H] [OUT alto] [OUT bajo] — en PROG: [dir] [P] [RAM] |
| USB UART (FT232R) | PuTTY a 115200 8N1, mismo monitor que en la Amiba7 |

**Poner los DIP S1/S2 (atrás de la tarjeta) en ON** para que HEX2 y HEX3 funcionen. El selector RUN/PROG (SW11) debe estar en RUN para programar por JTAG.

### LCD: "LCD Keypad Shield" 16x2 en el conector Arduino

El shield se monta directo en el conector Arduino Uno de la C5G, sin cables. El controlador `lcd_hd44780_4bit.vhd` lo maneja en **modo de 4 bits**.

| Shield | Arduino | GPIO | Pin FPGA |
|---|---|---|---|
| RS | D8 | GPIO11 | U22 |
| E | D9 | GPIO12 | P8 |
| D4 | D4 | GPIO7 | P20 |
| D5 | D5 | GPIO8 | T22 |
| D6 | D6 | GPIO9 | T19 |
| D7 | D7 | GPIO10 | U19 |
| RW | — | (soldado a GND en el shield) | — |

- **Alimentación:** el shield se alimenta del 5 V del conector. Las señales del FPGA son de 3.3 V, y una LCD HD44780 las acepta porque nunca lee datos (RW = 0).
- **Contraste:** se ajusta con el potenciómetro azul del shield.
- **Pines sin usar:** D10 (luz de fondo) no se maneja. En algunos shields ese pin hace corto con el transistor si se pone en 0, así que se deja como entrada. Los botones del shield (A0) tampoco se usan; los controles son los KEY de la tarjeta.
- **Pines compartidos:** los pines Arduino D4–D9 son los mismos que los GPIO7–GPIO12 del conector JP9, así que no conecte nada en esos pines de JP9.
- **Versión de 8 bits:** para una LCD cableada a JP9 en 8 bits está `lcd_hd44780.vhd` (es la que usa la Amiba7).

### Compilar
1. Abrir `quartus/sap1_c5g.qpf` en Quartus Prime Lite (versión 18.1 o posterior).
2. *Processing → Start Compilation*.
3. *Tools → Programmer* → `output_files/sap1_c5g.sof` por USB-Blaster.

## Versión a nivel de chips TTL (como el libro)

La carpeta `quartus/ttl/` tiene el SAP-1 armado con **los mismos 74xx de las Figs. 10-12 a 10-15**: mismo número de chip (C1…C48), mismos pines y mismo cableado.

| Chips | Bloque |
|---|---|
| C1, C2 74LS107 + C3 74LS126 | Contador de programa (contador de rizo con J = K = Cp) |
| C4 74LS173 + C5 74LS157 | MAR y selector switches/MAR |
| C6, C7 74189 | RAM 16x8 |
| C8, C9 74LS173 | Registro de instrucción |
| C10, C11 74LS173 + C12, C13 74LS126 | Acumulador |
| C14, C15 7486 + C16, C17 74LS83 + C18, C19 74LS126 | Sumador-restador |
| C20, C21 / C22, C23 74LS173 | Registro B / registro de salida |
| C27 7404 | Buffers de CLK, CLK' y CLR' |
| C31 7404, C32–C34 7420, C35 7404 | Decodificador de instrucción |
| C36–C38 74LS107 | Contador en anillo T1–T6 |
| C39–C43, C46 7400, C44 7420, C45 7410, C47, C48 7404 | Matriz de control |

**Archivos:**
- `src/ttl/ttl_*.vhd`: un modelo por chip. Los puertos llevan el **número de pin real** (`p7_CLK`, `p14_D1`…), y los símbolos `.bsf` también.
- `quartus/ttl/sap1_ttl_core.bdf`: el esquemático con los 45 chips.
- `quartus/ttl/sap1_ttl_c5g_top.bdf` y `sap1_ttl_c5g.qpf`: proyecto completo para la C5G, con los mismos pines, PuTTY, LCD shield, HEX y LEDs que la otra versión.
- `quartus/ttl/gen_ttl.py`: aquí está la lista de conexiones pin por pin. El script genera los modelos, los símbolos y el esquemático, y **simula** el circuito ejecutando el programa del libro. La simulación verifica las 33 palabras de control (5E3, BE3, 263, 1A3, 2C3, 2E1, 3C7, 3CF, 3F2…) y que OUT = 38H.

**Diferencias con el libro, por ser un FPGA:**
- **Bus W:** los 74LS126, 74LS173 y 74189 tienen salidas de tres estados como en el libro. Quartus las convierte en multiplexores al compilar (dará avisos de *tri-state converted*).
- **Reloj:** el 555 (C28) y los debouncers con 7400 (C24, C26, C25, C29) se reemplazan por `ttl_clock_gen.vhd`. Este bloque genera el reloj real de los chips a 2 Hz o 1 kHz, o un pulso por cada paso, y se detiene con HLT'. Quartus avisará que es un reloj derivado; a esas frecuencias no hay problema.
- **Interruptores S1–S4:** los maneja `switch_panel.vhd`. Al encender, "teclea" el programa de ejemplo en la RAM, igual que un operador; después escribe lo que llegue de los botones o de PuTTY. El interruptor S2 del libro (pone ME' a tierra en PROG) es una compuerta 7408 marcada **S2**.
- **74189:** entrega el **complemento** de lo que guarda (el libro no lo menciona), así que el panel escribe el dato complementado.
- **C9X:** es un 74LS173 extra que **no está en el libro**. Es una copia de C9 con la salida siempre activa, solo para mostrar el operando en la LCD.
- **Contención en PROG:** con S2 en PROG, el circuito del libro deja la RAM y el PC manejando el bus W a la vez. No afecta, porque en PROG la CPU está detenida.

**Uso:** abrir `quartus/ttl/sap1_ttl_c5g.qpf` y compilar. Los controles, PuTTY y la LCD funcionan igual que en la versión de bloques.

## Cómo generar y cargar el .bit

1. Abrir Vivado, ir a la consola Tcl y ejecutar: `cd <carpeta SAP1_Amiba7>` y luego `source create_project.tcl`. Otra opción es crear el proyecto a mano con la parte `xc7s25csga225-1` y agregar `src/`, `constraints/` y `sim/`.
2. El archivo se genera en `vivado/SAP1_Amiba7.runs/impl_1/sap1_amiba7_top.bit`.
3. Cargar el `.bit` con **INTegra 6.3.1** (versión con soporte para Amiba 7) o con el Hardware Manager de Vivado.

Para simular: en Vivado, use *Run Simulation*. El top de simulación es `tb_top_serial`, que corre 120 ms. La consola muestra las respuestas que verían en PuTTY (`PUTTY> ...`) y al final `OK: el programa cargado por serial dio OUT = 09h`. Para probar solo el núcleo, cambie el top de simulación a `tb_sap1_core`.

> **UART:** si PuTTY no muestra nada, intercambie los pines R11 y N11 en el `.xdc`. El manual no indica con claridad la dirección de TXD y RXD.
>
> Los botones del joystick se identifican como PB1–PB5 según el manual de la AMIBA 7. Si su tarjeta usa otro IOSTANDARD (por ejemplo, algún banco a 1.8 V), ajústelo en el `.xdc`.
