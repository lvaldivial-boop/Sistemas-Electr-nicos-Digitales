# SAP-3 en VHDL para AMIBA 7 (INTESC)

Computadora **SAP-3** de Malvino & Brown, *Digital Computer Electronics*, cap. 12, para la **AMIBA 7** (Spartan-7 XC7S25-1CSGA225, 50 MHz). El SAP-3 es compatible con el **8085**. Incluye los mismos periféricos que los proyectos SAP-1 y SAP-2: LCD 16x2, displays, LEDs, joystick y un **monitor con ensamblador 8085** para PuTTY.

## Arquitectura (modelo de programación, Fig. 12-1)

- **Registros:**
  - PC y SP de 16 bits.
  - A, B, C, D, E, H y L de 8 bits.
  - F, el registro de banderas.
  - Internamente también hay MAR, MDR e IR.
- **Pares de registros:**
  - BC, DE y HL. HL es el **apuntador de datos**: M = memoria[HL].
  - SP es el **apuntador de pila**.
  - PSW = A y F.
- **Banderas (Fig. 12-5):** `F = S Z 0 0 0 P 0 CY`.
  - S: signo. Z: cero. P: paridad par. CY: acarreo (o préstamo en las restas).
- **Pila:**
  - PUSH y CALL decrementan SP antes de escribir. POP y RET incrementan SP.
  - Después de CLR, SP = 0000H, así que el primer PUSH escribe en FFFFH. Como dice el libro, todo programa con subrutinas debe empezar con `LXI SP,dble`.
- **Memoria:**
  - 64 KB de RAM de doble puerto en la BRAM.
  - Los programas empiezan en **0800H**.
- **Puertos (iguales que en el SAP-2):**
  - **IN 01:** interruptores.
  - **IN 02:** devuelve 00H.
  - **OUT 03:** LEDs y displays.
  - **OUT 04:** envía un carácter a PuTTY.

## Instrucciones

Están las **233 instrucciones** del apéndice 6 del libro, con sus códigos y sus estados T. Quedan fuera DAA, DI, EI, RIM, SIM y RST 0-7, que son de BCD e interrupciones y no se ven en el capítulo 12. Esos códigos, y los no definidos, se ejecutan como NOP de 4 estados y se desensamblan como `???`.

| Grupo | Instrucciones | Estados T |
|---|---|---|
| Movimiento | MOV r,r · MOV r,M · MOV M,r · MVI r · MVI M | 4 · 7 · 7 · 7 · 10 |
| Aritméticas | ADD ADC SUB SBB r / M · ADI ACI SUI SBI | 4 / 7 · 7 |
| Lógicas | ANA XRA ORA CMP r / M · ANI XRI ORI CPI | 4 / 7 · 7 |
| Incremento | INR DCR r / M · INX DCX rp | 4 / 10 · 6 |
| Rotación y acarreo | RLC RRC RAL RAR · CMA STC CMC | 4 |
| Pares de registros | LXI rp · DAD rp · XCHG · SPHL · PCHL | 10 · 10 · 4 · 6 · 6 |
| Memoria | LDA STA · LHLD SHLD · LDAX STAX B/D | 13 · 16 · 7 |
| Saltos | JMP · JNZ JZ JNC JC JPO JPE JP JM | 10 · 10/7 |
| Subrutinas | CALL · CNZ CZ CNC CC CPO CPE CP CM | 18 · 18/9 |
| Retornos | RET · RNZ RZ RNC RC RPO RPE RP RM | 10 · 12/6 |
| Pila | PUSH POP B/D/H/PSW · XTHL | 12 / 10 · 16 |
| E/S y control | IN · OUT · NOP · HLT | 10 · 10 · 4 · 5 |

En los saltos, llamadas y retornos condicionales, la cifra mayor es cuando la condición se cumple. Las direcciones y los datos dobles se guardan con el byte bajo primero: `LXI SP,E000` = `31 00 E0`.

Afectan las banderas:
- ADD, ADC, SUB, SBB, ANA, XRA, ORA, CMP y las inmediatas cambian S, Z, P y CY. Las lógicas ponen CY = 0.
- INR y DCR cambian S, Z y P, pero no CY.
- DAD, las rotaciones, STC y CMC cambian solo CY.
- POP PSW carga las cuatro banderas.

## Controles

| Control | RUN | PROG |
|---|---|---|
| SW1…SW8 | puerto IN 01 | dato a escribir |
| PB1 | CLR (PC = dirección de inicio) y muestra la ayuda en PuTTY | dirección = 0800H |
| PB2 | un estado T (modo paso a paso) | siguiente dirección |
| PB3 | automático ↔ paso a paso | — |
| PB4 | **cambia la vista del 2.º renglón del LCD** | escribe el dato y avanza |
| PB5 | entra a PROG | regresa a RUN |

- **En RUN:**
  - LEDs: OUT 03.
  - Displays: `[estado T en decimal][OUT 3 en hexadecimal]`.
  - LCD, renglón 1: `0806T04 MOV A,M`, que es el PC, el estado T y la instrucción del IR.
  - LCD, renglón 2 (PB4 pasa a la siguiente vista):
    - `A40 B02 CBC D03`
    - `E84 H06 L40 F04`
    - `SPE000 S0Z0P1C0` (valores al terminar el programa precargado)
- **En PROG:**
  - Displays: la dirección.
  - LCD: `0800:31 LXI  SP` / `SW:00110001 =31`.

## Monitor y ensamblador (PuTTY: COM del canal B, 115200 8N1, Flow control None)

| Escriba | Efecto |
|---|---|
| `0800 LXI SP,E000` | ensambla en 0800H (**la dirección siempre con 4 dígitos**) |
| `MOV A,M` | ensambla en la dirección del indicador `0803>` |
| `0900 53 41 50` | escribe bytes (hasta 7 por línea con dirección, 8 sin ella) |
| `0900` | cambia la dirección actual |
| `L [aaaa]` | lista 16 instrucciones desensambladas |
| `D [aaaa]` | muestra 64 bytes |
| `R [aaaa]` | CLR y ejecuta a 2 Hz (por omisión desde 0800H) |
| `G [aaaa]` | CLR y ejecuta rápido (10 000 estados T por segundo) |
| `S` · `X` · `H` | un estado T · CLR y detener · ayuda |
| `V` | `PC=0819 SP=E000 A=40 B=02 C=BC D=03 E=84 H=06 L=40 SZPC=0010` (al terminar el programa precargado) |

Reglas del ensamblador:
- Los datos y las direcciones van en hexadecimal, sin la H. No hay etiquetas: los saltos llevan la dirección.
- Una línea se toma como bytes solo si **todos** sus campos tienen 2 dígitos, así que `CC 0900` es la instrucción CC.
- Cada línea ensamblada regresa desensamblada, por ejemplo `0815: CD 20 08  CALL 0820`.

## Programas de ejemplo

**Precargado: ejemplo 12-1 del libro, 700 + 900 = 1600 = 0640H en HL.**
- Corre solo al cargar el `.bit`.
- Una subrutina manda H y L al puerto 3, así que PuTTY muestra `OUT 3 = 06h` y `OUT 3 = 40h`.
- Al final los LEDs quedan en `01000000`.
- Dura 137 estados T, unos 70 s a 2 Hz.

```
0800 LXI SP,E000
MVI A,00
MVI B,02
MVI C,BC
MVI D,03
MVI E,84
ADD C
ADD E
MOV L,A
MVI A,00
ADC B
ADC D
MOV H,A
CALL 0820
HLT
0820 MOV A,H
OUT 03
MOV A,L
OUT 03
RET
```

**Multiplicación de 16 bits con DAD: 200 × 150 = 30000 = 7530H.** PuTTY muestra `OUT 3 = 75h` y luego `OUT 3 = 30h`. Dura 3695 estados.
```
0800 LXI SP,E000
LXI H,0000
LXI D,00C8
MVI B,96
DAD D
DCR B
JNZ 080B
CALL 0820
HLT
0820 MOV A,H
OUT 03
MOV A,L
OUT 03
RET
```

**Mensaje en PuTTY con apuntador, subrutina y pila.** Usa MOV A,M, INX H, PUSH/POP PSW y OUT 04. PuTTY muestra `SAP-3 AMIBA7`.
```
0800 LXI SP,E000
LXI H,0900
CALL 0820
HLT
0820 PUSH PSW
MOV A,M
ORA A
JZ 082C
OUT 04
INX H
JMP 0821
POP PSW
RET
0900 53 41 50 2D 33 20 41
4D 49 42 41 37 0D 0A
00
```

**Otros ejemplos del capítulo:**
- **12-2:** 900 − 700 con SUI y SBI. El resultado HL = 00C8H se ve con `V`.
- **12-3:** contador con CPI FF.
- **12-4:** copia el bloque 2000H-20FFH a 3000H-30FFH. Se revisa con `D 3000`.
- **PUSH/POP de la Fig. 12-10:** con AF = 1245H, porque F solo guarda S, Z, P y CY. Debe dar la pila `25 9A 78 56 45 12` en 20FAH-20FFH.

## Cómo generar y cargar

1. Extraiga el zip en una ruta sin espacios, por ejemplo `C:\SAP3_AMIBA7\`.
2. En la consola Tcl de Vivado: `cd C:/SAP3_AMIBA7/SAP3_Amiba7` y luego `source create_project.tcl`.
3. Cargue `vivado/SAP3_Amiba7.runs/impl_1/sap3_amiba7_top.bit` con INTegra y **cierre INTegra**.
4. Abra PuTTY y presione PB1 para que aparezca la ayuda.

**Simulación:** el top de simulación es `tb_sap3` y corre 400 ms. Prueba:
- el programa precargado (LEDs = 40H);
- la multiplicación 200 × 150 ensamblada por el UART (LEDs = 30H);
- el mensaje.

Debe terminar con `OK: 0640H, 200 x 150 = 7530H y mensaje SAP-3 AMIBA7`.

## Verificación

- **`tools/sap3ref.py`** es el modelo de referencia en Python. Simula la CPU estado T por estado T, el ensamblador y el desensamblador. Con él se comprobó lo siguiente:
  - Las 233 instrucciones tienen los estados T del apéndice 6, con la condición cumplida y sin cumplir.
  - Funcionan los ejemplos de banderas del capítulo 12 (ADD, ADC, SUB, SBB, INR, DCR, rotaciones, CMP, DAD, INX y XCHG).
  - Funcionan los ejemplos 12-1 a 12-4, la pila de la Fig. 12-10 y los programas de arriba.
  - Los 233 códigos pasan bien por el ensamblador y el desensamblador, de ida y de regreso.
  - `python3 sap3ref.py --vhdl` vuelve a generar `src/sap3_pkg.vhd`.
- **`tools/vhdl_mirror.py`** copia en Python, rama por rama, el proceso de `sap3_cpu.vhd`. Lo compara con el modelo en 3072 casos al azar y en los programas de ejemplo, y en todos coincide estado por estado.
- **Pendiente:** el VHDL todavía no se ha sintetizado ni simulado en Vivado, ni se ha probado en la tarjeta. Los módulos de UART, FIFO, LCD, displays y botones son los mismos que ya funcionan en el SAP-1.
