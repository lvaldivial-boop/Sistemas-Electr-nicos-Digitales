# bas2sap3: de BASIC al ensamblador del SAP-3

`bas2sap3.py` traduce un programa en **BASIC** (estilo Tiny BASIC, con números de línea) al ensamblador del SAP-3 (8085) en el formato del monitor de la AMIBA 7. Lo simula en la PC y, si se le da el puerto, lo carga en la tarjeta y lo ejecuta.

**No hace falta saber Python.** Solo hay que tenerlo instalado en la PC (python.org; al instalarlo marque *Add Python to PATH*), porque el traductor está escrito en Python.

## Pasos

1. Escriba su programa con el Bloc de notas y guárdelo con extensión `.bas`, por ejemplo `C:\SAP3_AMIBA7\SAP3_Amiba7\tools\ejemplos_basic\mio.bas`.
2. Abra una ventana de comandos de Windows (tecla Windows, escriba `cmd`, Enter) y escriba:
   ```
   cd C:\SAP3_AMIBA7\SAP3_Amiba7\tools
   python bas2sap3.py ejemplos_basic\mio.bas
   ```
   El traductor:
   - muestra en pantalla lo que saldría en PuTTY, los valores de OUT 3 y cuánto tarda;
   - crea `mio.asm`, con las líneas para el monitor;
   - crea `mio.lst`, con cada línea de BASIC y las instrucciones del 8085 en que se convirtió.

   Si hay un error, indica la línea de BASIC y qué está mal.
3. Para pasarlo a la tarjeta (con el SAP-3 ya cargado en la AMIBA 7):
   - instale una sola vez `pip install pyserial`;
   - **cierre PuTTY e INTegra**;
   - escriba:
     ```
     python bas2sap3.py ejemplos_basic\mio.bas --puerto COM7
     ```

   El programa se carga línea por línea, se ejecuta con `G` y la salida aparece en la misma ventana.

   Con `--sw 5A` se fija el valor de los interruptores para la simulación y con `--entrada 2,-4,-6` los números que el programa pedirá con INPUT.

   Si el programa usa INPUT, después de cargarlo el traductor le pide escribir los datos **en la misma ventana de cmd**: escriba el número y presione Enter. **Esc** detiene el programa. También puede abrir PuTTY y ejecutarlo con `G`.

## El BASIC que acepta

```
10 REM comentario                         (tambien  ' comentario)
20 LET A = 5                              (LET es opcional:  A = 5)
30 PRINT "TOTAL: "; A                     ;  junta   ,  deja un espacio
35 PRINT A; " ";                          ;  al final: no cambia de linea
40 IF A > 3 THEN 100                      salta a la linea 100
45 IF A = 0 THEN PRINT "CERO" ELSE PRINT "NO CERO"
50 GOTO 30
60 FOR I = 1 TO 10 STEP 2 : PRINT I : NEXT I
70 GOSUB 500                              500 ... : RETURN
80 OUT 3, A                               LEDs y displays (puerto 3)
85 OUT 4, 65                              un caracter a PuTTY (puerto 4)
90 POKE &H2000, A                         escribe un byte en la memoria
95 B = PEEK(&H2000) : S = INP(1)          lee la memoria / los interruptores
96 INPUT "A = "; A                        pide un numero en PuTTY (tambien INPUT A, B)
96 R = SQR(D) : M = ABS(X)                raiz cuadrada entera / valor absoluto
99 END                                    (o STOP)
```

- **Operadores:** `+ - * /` (división entera) y `MOD`; comparaciones `= <> < <= > >=`; `AND OR NOT` y paréntesis.
- **Números:** enteros con signo de −32768 a 32767, como en Tiny BASIC; `32767 + 1` da −32768. En hexadecimal se escriben `&H2000` o `$2000`; `&HE000` y mayores sirven como direcciones de memoria. `/` divide hacia cero (`-7 / 2` = −3) y `MOD` conserva el signo del dividendo (`-7 MOD 2` = −1).
- **Funciones:** `SQR(x)` da la raíz cuadrada entera (`SQR(10)` = 3) y `ABS(x)` el valor absoluto.
- **Variables:** nombres con letras y dígitos (`A`, `B1`, `SUMA`). Todas empiezan en 0.
- **Verdadero y falso:** las comparaciones valen 1 si son verdaderas y 0 si no.
- **Varias instrucciones en una línea** se separan con `:`. Después de `THEN`, todo lo que sigue en la línea solo se ejecuta si se cumple la condición.
- **FOR … NEXT** ejecuta el cuerpo al menos una vez, como el BASIC clásico. `STEP` debe ser un número fijo y puede ser negativo: `FOR I = 10 TO 0 STEP -1` llega hasta 0 sin problema.
- **INPUT** pide un número entero en la terminal: acepta el signo menos, hasta 5 cifras, retroceso para corregir y Enter para terminar. Sin texto, escribe `? `. Los números se leen por el puerto IN 02 (requiere el bitstream con IN 02, de la versión del 12 de noviembre o posterior).
- **No hay** arreglos, textos en variables, números con punto decimal ni funciones definidas por el usuario. Para mostrar decimales, multiplique por 10 o por 100 y escriba la parte entera y la decimal por separado, como en `cuadratica.bas`. En lugar de arreglos use `POKE` y `PEEK` en una zona libre, por ejemplo a partir de 2000H.

## Ejemplos (carpeta `ejemplos_basic`)

| Programa | Qué muestra | Tiempo con G |
|---|---|---|
| `primos.bas` | primos menores que 60, con FOR, IF…THEN, GOTO y MOD | 53 s |
| `tabla.bas` | tabla de multiplicar del número de los interruptores (INP) | 12 s |
| `fibonacci.bas` | serie de Fibonacci hasta 10 000 | 12 s |
| `subrutina.bas` | GOSUB y RETURN: suma de cuadrados | 5 s |
| `memoria.bas` | POKE y PEEK: copia de un bloque como el ejemplo 12-4 | 4 s |
| `contador.bas` | cuenta atrás en los LEDs con STEP -1 e IF…THEN…ELSE | 4 s |
| `cuadratica.bas` | ecuación de segundo grado con INPUT: negativos, SQR, fracciones y un decimal | 4 s |

Con `G`, la tarjeta ejecuta 10 000 estados T por segundo y una división tarda unos 900 estados. Para que todo corra 10 veces más rápido, cambie en `src/sap3_amiba7_top.vhd` la línea `FAST_HZ : natural := 10_000` por `100_000` y vuelva a generar el bitstream.

## Cómo funciona por dentro

El traductor convierte cada línea de BASIC en instrucciones del 8085:
- `GOTO` es `JMP`.
- `GOSUB` y `RETURN` son `CALL` y `RET`, y usan la pila en E000H.
- Las expresiones se calculan en HL.
- `*`, `/`, `MOD`, `SQR` y `PRINT` de números usan rutinas de apoyo: R_MUL, R_DIV y R_SDIV (división con signo), R_SQR, R_PUTSD y R_PUTS.
- `<` y `>` comparan con signo: se invierte el bit 15 de los dos números y se restan con SUB y SBB.

El listado `.lst` muestra todo esto línea por línea, así que también sirve para estudiar cómo trabaja un compilador. La parte que genera el código es la misma de `py2sap3.py`, que se probó contra Python en más de 100 programas y operaciones.

> No pegue el `.asm` completo en PuTTY. El monitor responde más texto del que recibe y su memoria de entrada (64 bytes) se llena a la segunda o tercera línea pegada. Use `--puerto`, que espera a que el monitor termine cada línea.
