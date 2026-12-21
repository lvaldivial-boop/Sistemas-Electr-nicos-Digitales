# SAP-2 en VHDL para AMIBA 7 (INTESC)

Computadora **SAP-2** de Malvino & Brown, *Digital Computer Electronics*, cap. 11, para la **AMIBA 7** (Spartan-7 XC7S25-1CSGA225, 50 MHz). Incluye los mismos periféricos que el proyecto SAP-1: LCD 16x2, displays, LEDs, joystick y un **monitor con ensamblador** para PuTTY.

## Arquitectura

- **Registros:** PC (16 bits), MAR (16 bits), MDR, IR, A, TMP, B, C (8 bits). Banderas **S** (signo) y **Z** (cero).
- **Memoria:** 64 KB (0000H–FFFFH) en BRAM. En el libro, 0000H–07FFH es la ROM del monitor; aquí el monitor está hecho en hardware, así que toda la memoria es RAM. Los programas empiezan en **0800H**, como en el libro.
- **Puertos de E/S:**
  - **IN 01:** interruptores SW1…SW8, en lugar del teclado hexadecimal.
  - **IN 02:** reservado, devuelve 00H.
  - **OUT 03:** LEDs y displays (el display hexadecimal del libro). El monitor avisa `OUT 3 = xxh`.
  - **OUT 04:** manda el byte de A como carácter a PuTTY (la salida serie del libro).
- **CALL / RET:** la dirección de regreso se guarda en **FFFEH** (byte bajo) y **FFFFH** (byte alto). El SAP-2 no tiene pila.
- **Estados T:** cada instrucción dura los estados T de la tabla del libro. La búsqueda es T1 MAR←PC, T2 PC←PC+1 y T3 IR←M.

## Instrucciones (42 del libro + NOP)

Los bytes de las direcciones se guardan con el byte bajo primero, como en el 8085: `JMP 0806` = `C3 06 08`.

| Instrucción | Código | Bytes | Estados T |
|---|---|---|---|
| ADD B | 80 | 1 | 4 |
| ADD C | 81 | 1 | 4 |
| ANA B | A0 | 1 | 4 |
| ANA C | A1 | 1 | 4 |
| ANI byte | E6 | 2 | 7 |
| CALL dir | CD | 3 | 18 |
| CMA | 2F | 1 | 4 |
| DCR A | 3D | 1 | 4 |
| DCR B | 05 | 1 | 4 |
| DCR C | 0D | 1 | 4 |
| HLT | 76 | 1 | 5 |
| IN byte | DB | 2 | 10 |
| INR A | 3C | 1 | 4 |
| INR B | 04 | 1 | 4 |
| INR C | 0C | 1 | 4 |
| JM dir | FA | 3 | 10/7 |
| JMP dir | C3 | 3 | 10 |
| JNZ dir | C2 | 3 | 10/7 |
| JZ dir | CA | 3 | 10/7 |
| LDA dir | 3A | 3 | 13 |
| MOV A,B | 78 | 1 | 4 |
| MOV A,C | 79 | 1 | 4 |
| MOV B,A | 47 | 1 | 4 |
| MOV B,C | 41 | 1 | 4 |
| MOV C,A | 4F | 1 | 4 |
| MOV C,B | 48 | 1 | 4 |
| MVI A,byte | 3E | 2 | 7 |
| MVI B,byte | 06 | 2 | 7 |
| MVI C,byte | 0E | 2 | 7 |
| NOP | 00 | 1 | 4 |
| ORA B | B0 | 1 | 4 |
| ORA C | B1 | 1 | 4 |
| ORI byte | F6 | 2 | 7 |
| OUT byte | D3 | 2 | 10 |
| RAL | 17 | 1 | 4 |
| RAR | 1F | 1 | 4 |
| RET | C9 | 1 | 10 |
| STA dir | 32 | 3 | 13 |
| SUB B | 90 | 1 | 4 |
| SUB C | 91 | 1 | 4 |
| XRA B | A8 | 1 | 4 |
| XRA C | A9 | 1 | 4 |
| XRI byte | EE | 2 | 7 |

Banderas: ADD, SUB, ANA, ORA, XRA, ANI, ORI, XRI, INR y DCR actualizan S y Z. Los saltos JM, JZ y JNZ tardan 10 estados si saltan y 7 si no.

## Controles

| Control | RUN | PROG |
|---|---|---|
| SW1…SW8 | puerto IN 01 | dato a escribir |
| PB1 | CLR (PC = dirección de inicio) y muestra la ayuda en PuTTY | dirección = 0800H |
| PB2 | un estado T (modo paso a paso) | siguiente dirección |
| PB3 | automático ↔ paso a paso | — |
| PB4 | — | escribe el dato y avanza |
| PB5 | entra a PROG | regresa a RUN |

- **En RUN:**
  - LEDs: OUT 03.
  - Displays: `[estado T en decimal][OUT 3 en hexadecimal]`.
  - LCD: `PC0806 T04 ADD ` / `A05 B0C C08 S0Z1`.
- **En PROG:**
  - Displays: la dirección.
  - LCD: `P0800 3E MVI` / `SW:00000101 =05`.

## Monitor y ensamblador (PuTTY: COM del canal B, 115200 8N1, Flow control None)

| Escriba | Efecto |
|---|---|
| `0800 MVI A,05` | ensambla en 0800H (**la dirección siempre con 4 dígitos**) |
| `ADD B` | ensambla en la dirección del indicador `0802>` |
| `0900 3E 05 76` | escribe bytes en hexadecimal |
| `0900` | cambia la dirección actual |
| `L [aaaa]` | lista 16 instrucciones desensambladas |
| `D [aaaa]` | muestra 64 bytes |
| `R [aaaa]` | CLR y ejecuta a 2 Hz (por omisión desde 0800H) |
| `G [aaaa]` | CLR y ejecuta rápido (10 000 estados T por segundo) |
| `S` · `X` · `V` · `H` | un estado T · CLR y detener · registros · ayuda |

Cada línea ensamblada se muestra de regreso ya desensamblada, por ejemplo `0808: C2 06 08  JNZ  0806`. También se puede pegar un programa completo con clic derecho en PuTTY.

## Programas de ejemplo

**Precargado: multiplicación 12 × 8 = 96 (60H).** Corre solo al cargar el `.bit`; los LEDs quedan en `01100000`.
```
0800 MVI A,00
MVI B,0C
MVI C,08
ADD B
DCR C
JNZ 0806
OUT 03
HLT
```

**División 20 ÷ 6 = 3, residuo 2.** Después de escribirlo, ejecútelo con `G`. PuTTY muestra `OUT 3 = 03h` y luego `OUT 3 = 02h`.
```
0800 MVI A,14
MVI B,06
MVI C,00
SUB B
JM 080E
INR C
JMP 0806
ADD B
MOV B,A
MOV A,C
OUT 03
MOV A,B
OUT 03
HLT
```

**"HOLA" en PuTTY con una subrutina (OUT 04, CALL y RET).** Ejecútelo con `G`.
```
0800 MVI A,48
CALL 0820
MVI A,4F
CALL 0820
MVI A,4C
CALL 0820
MVI A,41
CALL 0820
HLT
0820 OUT 04
RET
```

**Leer los interruptores:** `0800 IN 01`, `CMA`, `OUT 03`, `HLT`. Los LEDs muestran el complemento de los interruptores.

## Cómo generar y cargar

1. Extraiga el zip en una ruta sin espacios, por ejemplo `C:\SAP2_AMIBA7\`.
2. En la consola Tcl de Vivado: `cd C:/SAP2_AMIBA7/SAP2_Amiba7` y luego `source create_project.tcl`.
3. Cargue `vivado/SAP2_Amiba7.runs/impl_1/sap2_amiba7_top.bit` con INTegra y **cierre INTegra**.
4. Abra PuTTY y presione PB1 para que aparezca la ayuda.

**Simulación:** el top de simulación es `tb_sap2` y corre 200 ms. Revisa la multiplicación precargada y luego ensambla y ejecuta la división por el UART. Debe terminar con `OK: 12 x 8 = 60H y 20 / 6 = 3 residuo 2`.

## Verificación

- `tools/sap2ref.py` es un modelo de referencia en Python que simula la CPU estado T por estado T, el ensamblador y el desensamblador. Ahí se comprobó que las 43 instrucciones tardan los estados T del libro, y que funcionan la multiplicación, la división, "HOLA" con CALL/RET e IN 01. El VHDL de la CPU sigue ese modelo estado por estado.
- El VHDL todavía no se ha compilado ni probado en la tarjeta. Los módulos de UART, FIFO, LCD, displays y botones son los mismos que ya funcionan en el proyecto SAP-1.
