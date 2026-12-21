#!/usr/bin/env python3
"""analizador.py : convierte una captura del analizador logico (practica T)
a un archivo .vcd para GTKWave o PulseView.

La captura es el texto que envia el FPGA por la UART:
  #T=d                (d = codigo del periodo de muestreo, 0..7)
  000 01011010        (numero de muestra en hex y canales ch7..ch0)
  ...
  #FIN
Se puede guardar con el registro de sesion de PuTTY (Session > Logging >
Printable output) o recibirla directo con --puerto (requiere pyserial).

Uso:
  python3 analizador.py captura.txt -o captura.vcd
  python3 analizador.py --puerto COM5 -o captura.vcd   (despues presiona paso)
"""
import argparse
import re
import sys

PERIODO_NS = [20, 100, 1_000, 10_000, 100_000, 1_000_000, 10_000_000, 100_000_000]
NOMBRES = ["ch0_555", "ch1_q0", "ch2_q1", "ch3_q2", "ch4_q3", "ch5_rco", "ch6_paso", "ch7_rx"]


def leer_lineas_puerto(puerto):
    try:
        import serial
    except ImportError:
        sys.exit("Falta pyserial: pip install pyserial")
    with serial.Serial(puerto, 115200, timeout=30) as s:
        print("Esperando la captura... (presiona paso en la tarjeta)")
        while True:
            ln = s.readline().decode("ascii", "replace").strip()
            if not ln:
                sys.exit("Tiempo de espera agotado")
            yield ln
            if ln.startswith("#FIN"):
                return


def convertir(lineas):
    periodo = None
    muestras = []
    for ln in lineas:
        ln = ln.strip()
        m = re.match(r"#T=([0-7])", ln)
        if m:
            periodo = PERIODO_NS[int(m.group(1))]
            muestras = []
            continue
        m = re.match(r"([0-9A-Fa-f]{3}) ([01]{8})$", ln)
        if m:
            muestras.append((int(m.group(1), 16), m.group(2)))
    if periodo is None or not muestras:
        raise ValueError("no se encontro una captura completa (#T=... y muestras)")
    return periodo, muestras


def escribir_vcd(periodo, muestras, ruta):
    ids = [chr(97 + i) for i in range(8)]      # a..h
    with open(ruta, "w", encoding="ascii") as f:
        f.write("$timescale 1ns $end\n$scope module analizador $end\n")
        for i in range(8):
            f.write(f"$var wire 1 {ids[i]} {NOMBRES[i]} $end\n")
        f.write("$upscope $end\n$enddefinitions $end\n")
        ant = None
        for n, bits in muestras:
            canales = bits[::-1]          # el texto trae ch7..ch0
            if canales != ant:
                f.write(f"#{n * periodo}\n")
                for i in range(8):
                    if ant is None or canales[i] != ant[i]:
                        f.write(f"{canales[i]}{ids[i]}\n")
                ant = canales
        f.write(f"#{len(muestras) * periodo}\n")


def main():
    p = argparse.ArgumentParser(description="Captura del analizador -> VCD")
    p.add_argument("captura", nargs="?", help="archivo de texto con la captura")
    p.add_argument("--puerto", help="leer directo del puerto serie")
    p.add_argument("-o", "--salida", default="captura.vcd")
    a = p.parse_args()
    if a.puerto:
        lineas = list(leer_lineas_puerto(a.puerto))
    elif a.captura:
        with open(a.captura, encoding="ascii", errors="replace") as f:
            lineas = f.readlines()
    else:
        sys.exit("Indica un archivo de captura o --puerto")
    periodo, muestras = convertir(lineas)
    escribir_vcd(periodo, muestras, a.salida)
    print(f"{len(muestras)} muestras, periodo {periodo} ns -> {a.salida}")


if __name__ == "__main__":
    main()
