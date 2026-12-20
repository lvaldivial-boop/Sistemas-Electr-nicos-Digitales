# py2sap3: de Python al ensamblador del SAP-3

`py2sap3.py` compila un **Python reducido** al ensamblador del SAP-3 (8085) en el formato que acepta el monitor de la AMIBA 7. Simula el resultado con el modelo `sap3ref.py` y, si se le indica el puerto, lo carga en la tarjeta y lo ejecuta.

## Uso

Use una PC con Python 3. Para cargar el programa en la tarjeta instale una vez `pip install pyserial`.

```
cd C:\SAP3_AMIBA7\SAP3_Amiba7\tools
python py2sap3.py ejemplos_python\primos.py
python py2sap3.py ejemplos_python\primos.py --puerto COM7
python py2sap3.py ejemplos_python\interruptores.py --sw 5A
```

- Sin opciones, compila y simula. Escribe `primos.asm` (las líneas para el monitor) y `primos.lst` (el listado con direcciones, bytes, etiquetas y la línea de Python de cada parte). También muestra en pantalla lo que imprimiría PuTTY, los valores de OUT 3 y los estados T.
- `--puerto COM7` además carga el programa en la tarjeta línea por línea: espera la respuesta del monitor antes de mandar la siguiente. Después lo ejecuta con `G` y muestra la salida. **Cierre PuTTY e INTegra antes de usarlo**, porque el puerto solo puede tenerlo abierto un programa a la vez.
- `--sw 5A` fija el valor de los interruptores en la simulación.

> **No pegue el .asm completo en PuTTY.** Por cada línea el monitor responde unas tres veces más texto del que recibe, y su memoria de entrada (64 bytes) se llena a la segunda o tercera línea pegada. Use `--puerto`, o pegue el programa de 2 en 2 líneas.

## Qué acepta

| Elemento | Ejemplo |
|---|---|
| Números enteros sin signo de 16 bits (0 a 65535) | `x = 1234` · `y = 0x2000` |
| Operadores | `+ - * // % & \| ^ ~ << >>` (`<< >>` con un número fijo) |
| Comparaciones y lógica | `== != < <= > >=` · `a < b < c` · `and or not` |
| Asignaciones | `x = e` · `a, b = b, a + b` · `x += e` (y `-= *= //= %= &= \|= ^= <<= >>=`) |
| Control | `if / elif / else` · `while` · `for i in range(a, b, paso)` · `break` · `continue` · `pass` |
| Funciones | `def f(a, b): ... return e` · `global x` |
| Entrada | `a = int(input("A = "))` pide un número en PuTTY (por IN 02); para simular use `--entrada 12,5` |
| Tarjeta | `out(x)` LEDs/displays (OUT 03) · `putc(x)` carácter a PuTTY (OUT 04) · `sw()` interruptores (IN 01) · `mem[a]` byte de memoria · `halt()` |
| Texto | `print("Total:", n)` · `print(n, end=" ")` · `print(a, b, sep="-")` |

**Diferencias con Python:**
- Las cuentas dan la vuelta al pasar de 65535, como en el 8085 (`65535 + 1` da 0), y no hay negativos (`-1` es 65535).
- Las comparaciones valen 1 o 0, así que `print(3 > 2)` escribe 1 donde Python escribe True.
- No hay listas, textos en variables, números con punto decimal, f-strings, import ni recursión.
- En lugar de listas use `mem[direccion]`, por ejemplo a partir de 2000H.

## Cómo queda el programa

- **Memoria:**
  - El programa empieza en 0800H y la pila en E000H (`LXI SP,E000`).
  - Las variables y los textos van después del código, 2 bytes por variable.
  - Cada función tiene sus variables en memoria fija; por eso no se permite la recursión.
- **Cuentas:**
  - Cada expresión se calcula en **HL**. El segundo operando va en **DE** y los resultados intermedios en la pila.
  - `*`, `//`, `%` y `print` de números usan rutinas de apoyo que se agregan solo si el programa las necesita: R_MUL (multiplicación por corrimientos), R_DIV (división con restauración), R_PUTD (decimal) y R_PUTS (texto).
- **Rapidez:** con `G` la tarjeta ejecuta 10 000 estados T por segundo. Una división de 16 bits tarda unos 900 estados, así que los programas con muchas divisiones tardan decenas de segundos; el compilador muestra el tiempo estimado. Para que corran 10 veces más rápido, en `src/sap3_amiba7_top.vhd` cambie `FAST_HZ : natural := 10_000` por `100_000` y vuelva a generar el bitstream.

## Ejemplos (carpeta `ejemplos_python`)

| Programa | Qué muestra | Estados T |
|---|---|---|
| `primos.py` | primos menores que 60, con `while`, `%` y `break` | 505 741 |
| `fibonacci.py` | serie hasta 10 000, con `a, b = b, a + b` | 119 678 |
| `mcd.py` | funciones con parámetros y `return` (Euclides) | 34 215 |
| `tabla.py` | `for` anidados, `continue`, `break` y `range` hacia atrás | 220 062 |
| `interruptores.py` | `sw()`, `&`, `>>` y `out(~sw())` | 5 936 |
| `memoria.py` | `mem[...]`, copia de un bloque como el ejemplo 12-4 | 32 433 |
| `collatz.py` | `global`, `//` y `3 * n + 1` | 487 331 |

## Verificación

`python prueba_py2sap3.py` hace lo siguiente:
- Ejecuta cada ejemplo y varios programas de prueba en Python normal y, ya compilados, en el modelo SAP-3. Compara el texto impreso, los valores de OUT 3 y la memoria escrita con `mem[]`.
- Revisa además 120 operaciones al azar.
- Revisa que las líneas del `.asm`, pasadas por el ensamblador del monitor, den exactamente los mismos bytes.
- Comprueba que se detectan los errores de compilación más comunes.

El envío por `--puerto` todavía no se ha probado con la tarjeta.
