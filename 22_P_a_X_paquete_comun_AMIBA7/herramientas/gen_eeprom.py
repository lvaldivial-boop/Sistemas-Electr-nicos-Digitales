#!/usr/bin/env python3
"""gen_eeprom.py : contenido de la EEPROM 28C16 emulada (practica U).

Genera la tabla del decodificador decimal y la entrega de tres formas:
  1. ttl/eeprom_contenido.vhd : paquete VHDL con el contenido inicial
     (la EEPROM ya viene "programada" al cargar el bitstream);
  2. un archivo de texto con las ordenes "W aaa dd" para pegarlas en PuTTY
     o enviarlas con este mismo script;
  3. envio directo por el puerto serie (requiere pyserial: pip install pyserial);
  4. un binario de 2048 bytes para grabar una 28C16 real con el programador T48.

Uso:
  python3 gen_eeprom.py decimal                 # escribe ttl/eeprom_contenido.vhd
  python3 gen_eeprom.py vacia                   # EEPROM borrada (todo FF)
  python3 gen_eeprom.py decimal --ordenes ordenes.txt
  python3 gen_eeprom.py decimal --puerto COM5   # programa la EEPROM por UART
  python3 gen_eeprom.py decimal --bin decimal.bin   # para el T48 (28C16 real)

Tabla decimal (direccion de 11 bits = signo, digito d (2 bits), valor (8 bits)):
  sin signo (A10 = 0): digito d del numero 0..255; el digito 3 vale 0
  con signo (A10 = 1): valor en complemento a 2 (-128..127); los digitos
                       0..2 son la magnitud y el digito 3 vale 1 si es negativo
"""
import argparse
import os
import sys
import time

BITS = 11
TAM = 1 << BITS


def tabla_decimal():
    t = []
    for a in range(TAM):
        signo = (a >> 10) & 1
        d = (a >> 8) & 3
        v = a & 0xFF
        if signo:
            n = v - 256 if v > 127 else v
            m = abs(n)
            dig = [m % 10, (m // 10) % 10, (m // 100) % 10, 1 if n < 0 else 0]
        else:
            dig = [v % 10, (v // 10) % 10, (v // 100) % 10, 0]
        t.append(dig[d])
    return t


def tabla_vacia():
    return [0xFF] * TAM


def escribir_vhdl(t, ruta):
    lineas = [
        "-- eeprom_contenido.vhd : contenido inicial de la EEPROM emulada.",
        "-- Generado por herramientas/gen_eeprom.py. No editar a mano.",
        "library ieee;",
        "use ieee.std_logic_1164.all;",
        "use work.mem_pkg.all;",
        "",
        "package eeprom_contenido_pkg is",
        f"  constant EEPROM_BITS : natural := {BITS};",
        f"  constant EEPROM_INIT : byte_array(0 to {TAM - 1}) := (",
    ]
    for i in range(0, TAM, 16):
        fila = ", ".join(f'x"{b:02X}"' for b in t[i:i + 16])
        fin = "," if i + 16 < TAM else ""
        lineas.append(f"    {fila}{fin}   -- {i:03X}")
    lineas += ["  );", "end package;", ""]
    with open(ruta, "w", encoding="ascii") as f:
        f.write("\n".join(lineas))


def ordenes(t, solo_distintos_de_ff=True):
    for a, b in enumerate(t):
        if solo_distintos_de_ff and b == 0xFF:
            continue
        yield f"W {a:03X} {b:02X}"


def enviar(t, puerto):
    try:
        import serial
    except ImportError:
        sys.exit("Falta pyserial: pip install pyserial")
    with serial.Serial(puerto, 115200, timeout=1) as s:
        s.reset_input_buffer()
        lista = list(ordenes(t))
        for i, o in enumerate(lista):
            s.write((o + "\r").encode("ascii"))
            resp = s.read_until(b"OK\r\n")      # el nucleo responde OK tras tWC
            if not resp.endswith(b"OK\r\n"):
                sys.exit(f"Sin respuesta en la orden {o!r}")
            if i % 128 == 0:
                print(f"{i}/{len(lista)}")
        print("EEPROM programada:", len(lista), "bytes")


def main():
    p = argparse.ArgumentParser(description=__doc__,
                                formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("tabla", choices=["decimal", "vacia"])
    p.add_argument("--vhdl", default=os.path.join(os.path.dirname(__file__), "..",
                                                  "ttl", "eeprom_contenido.vhd"))
    p.add_argument("--ordenes", help="archivo de texto con las ordenes W")
    p.add_argument("--puerto", help="puerto serie (COM5, /dev/ttyUSB0...)")
    p.add_argument("--bin", help="binario de 2048 bytes para un programador (T48)")
    a = p.parse_args()

    t = tabla_decimal() if a.tabla == "decimal" else tabla_vacia()
    escribir_vhdl(t, a.vhdl)
    print("Escrito", os.path.normpath(a.vhdl))
    if a.ordenes:
        with open(a.ordenes, "w", encoding="ascii") as f:
            for o in ordenes(t):
                f.write(o + "\r\n")
        print("Escrito", a.ordenes)
    if a.bin:
        with open(a.bin, "wb") as f:
            f.write(bytes(t))
        print("Escrito", a.bin)
    if a.puerto:
        enviar(t, a.puerto)


if __name__ == "__main__":
    main()
