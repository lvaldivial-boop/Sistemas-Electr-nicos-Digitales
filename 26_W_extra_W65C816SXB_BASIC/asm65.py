#!/usr/bin/env python3
"""asm65.py : ensamblador minimo de 6502 para la practica W.

Admite las 151 instrucciones documentadas del 6502 (NMOS). Para las
instrucciones nuevas del 65C02 o del 65C816 usa ca65 (cc65) o el ensamblador
de WDC; los programas de la practica estan escritos con una sintaxis que ca65
tambien acepta.

Sintaxis:
  etiqueta:  instruccion operando   ; comentario
  NOMBRE = expresion                (constante)
  .org expr  .byte a, b, "texto"  .word expr  .include "archivo"
  Numeros: $FF (hex), %1010 (binario), 255 (decimal), 'A' (caracter)
  Operadores: + - y los prefijos < (byte bajo) y > (byte alto)
  Modos: #imm  zp  zp,X  abs  abs,X  abs,Y  (zp),Y  (zp,X)  (abs)  A  relativo
  Una constante definida ANTES de usarse y menor que 256 se ensambla como
  pagina cero; las etiquetas siempre como absolutas (2 bytes).

Uso:
  ROM:  python3 asm65.py programa.s -o programa.bin [--vhdl rom65_contenido.vhd]
                         [--lst programa.lst] [--base E000] [--tam 8192]
  RAM:  python3 asm65.py programa.s --monitor programa.txt --lst programa.lst
        (programa.txt se pega en el monitor: lineas "0300: A9 01 ...")
"""
import argparse
import os
import re
import sys

# Juego completo de instrucciones documentadas del 6502 (NMOS): 151 codigos.
# (mnemonico, modo) -> opcode.  Modos: imp acc imm zp zpx zpy abs abx aby izy izx ind rel
# CICLOS[opcode] = ciclos de reloj; los codigos de PAGINA suman 1 si el indice
# cruza de pagina, y los saltos relativos suman 1 si se toman (+1 si cruzan).
_GRUPO1 = {"imm": (0x09, 2), "zp": (0x05, 3), "zpx": (0x15, 4), "abs": (0x0D, 4),
           "abx": (0x1D, 4), "aby": (0x19, 4), "izx": (0x01, 6), "izy": (0x11, 5)}
_TABLA = {
    "ORA": 0x00, "AND": 0x20, "EOR": 0x40, "ADC": 0x60, "LDA": 0xA0, "CMP": 0xC0, "SBC": 0xE0,
}
OPC = {}
CICLOS = {}
PAGINA = set()


def _def(mn, md, op, cic, pag=False):
    OPC[(mn, md)] = op
    CICLOS[op] = cic
    if pag:
        PAGINA.add(op)


for _mn, _base in _TABLA.items():
    for _md, (_op, _c) in _GRUPO1.items():
        _def(_mn, _md, _base + _op, _c, _md in ("abx", "aby", "izy"))
for _md, (_op, _c) in _GRUPO1.items():                     # STA: sin inmediato
    if _md != "imm":
        _def("STA", _md, 0x80 + _op, {"abx": 5, "aby": 5, "izy": 6}.get(_md, _c))
for _mn, _base in {"ASL": 0x00, "ROL": 0x20, "LSR": 0x40, "ROR": 0x60}.items():
    _def(_mn, "acc", _base + 0x0A, 2)
    _def(_mn, "zp", _base + 0x06, 5)
    _def(_mn, "zpx", _base + 0x16, 6)
    _def(_mn, "abs", _base + 0x0E, 6)
    _def(_mn, "abx", _base + 0x1E, 7)
for _mn, _base in {"DEC": 0xC0, "INC": 0xE0}.items():
    _def(_mn, "zp", _base + 0x06, 5)
    _def(_mn, "zpx", _base + 0x16, 6)
    _def(_mn, "abs", _base + 0x0E, 6)
    _def(_mn, "abx", _base + 0x1E, 7)
for _mn, _op in {"BPL": 0x10, "BMI": 0x30, "BVC": 0x50, "BVS": 0x70,
                 "BCC": 0x90, "BCS": 0xB0, "BNE": 0xD0, "BEQ": 0xF0}.items():
    _def(_mn, "rel", _op, 2)
for _mn, _op in {"BRK": 0x00, "PHP": 0x08, "CLC": 0x18, "PLP": 0x28, "SEC": 0x38,
                 "RTI": 0x40, "PHA": 0x48, "CLI": 0x58, "RTS": 0x60, "PLA": 0x68,
                 "SEI": 0x78, "DEY": 0x88, "TXA": 0x8A, "TYA": 0x98, "TXS": 0x9A,
                 "TAY": 0xA8, "TAX": 0xAA, "CLV": 0xB8, "TSX": 0xBA, "INY": 0xC8,
                 "DEX": 0xCA, "CLD": 0xD8, "INX": 0xE8, "NOP": 0xEA, "SED": 0xF8}.items():
    _def(_mn, "imp", _op, {"BRK": 7, "PHP": 3, "PHA": 3, "PLP": 4, "PLA": 4,
                           "RTI": 6, "RTS": 6}.get(_mn, 2))
_def("BIT", "zp", 0x24, 3)
_def("BIT", "abs", 0x2C, 4)
_def("JMP", "abs", 0x4C, 3)
_def("JMP", "ind", 0x6C, 5)
_def("JSR", "abs", 0x20, 6)
_def("LDX", "imm", 0xA2, 2)
_def("LDX", "zp", 0xA6, 3)
_def("LDX", "zpy", 0xB6, 4)
_def("LDX", "abs", 0xAE, 4)
_def("LDX", "aby", 0xBE, 4, True)
_def("LDY", "imm", 0xA0, 2)
_def("LDY", "zp", 0xA4, 3)
_def("LDY", "zpx", 0xB4, 4)
_def("LDY", "abs", 0xAC, 4)
_def("LDY", "abx", 0xBC, 4, True)
_def("STX", "zp", 0x86, 3)
_def("STX", "zpy", 0x96, 4)
_def("STX", "abs", 0x8E, 4)
_def("STY", "zp", 0x84, 3)
_def("STY", "zpx", 0x94, 4)
_def("STY", "abs", 0x8C, 4)
for _mn, _base in {"CPY": 0xC0, "CPX": 0xE0}.items():
    _def(_mn, "imm", _base, 2)
    _def(_mn, "zp", _base + 0x04, 3)
    _def(_mn, "abs", _base + 0x0C, 4)
assert len(OPC) == 151, len(OPC)
TAM_MODO = {"imp": 1, "acc": 1, "imm": 2, "zp": 2, "zpx": 2, "zpy": 2, "izy": 2, "izx": 2,
            "rel": 2, "abs": 3, "abx": 3, "aby": 3, "ind": 3}
ZP_DE_ABS = {"abs": "zp", "abx": "zpx", "aby": "zpy"}


class Error(Exception):
    pass


class Ensamblador:
    def __init__(self):
        self.sim = {}          # nombre -> valor
        self.const = set()     # nombres definidos con '='
        self.lineas = []       # (archivo, n, texto)

    # --- lectura con .include ---
    def leer(self, ruta):
        base = os.path.dirname(ruta)
        with open(ruta, encoding="utf-8") as f:
            for n, t in enumerate(f, 1):
                m = re.match(r'\s*\.include\s+"([^"]+)"', t, re.I)
                if m:
                    self.leer(os.path.join(base, m.group(1)))
                else:
                    self.lineas.append((ruta, n, t.rstrip("\n")))

    # --- expresiones ---
    def valor(self, e, final):
        e = e.strip()
        if e.startswith("<"):
            return self.valor(e[1:], final) & 0xFF
        if e.startswith(">"):
            return (self.valor(e[1:], final) >> 8) & 0xFF
        partes = re.split(r"([+-])", e)
        total, signo = 0, 1
        for p in partes:
            p = p.strip()
            if p == "+":
                signo = 1
            elif p == "-":
                signo = -1
            elif p == "":
                continue
            else:
                total += signo * self.atomo(p, final)
        return total

    def atomo(self, p, final):
        if p.startswith("$"):
            return int(p[1:], 16)
        if p.startswith("%"):
            return int(p[1:], 2)
        if re.fullmatch(r"\d+", p):
            return int(p)
        if len(p) == 3 and p[0] == p[2] == "'":
            return ord(p[1])
        if p == "*":
            return self.pc
        if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", p):
            if p in self.sim:
                return self.sim[p]
            if final:
                raise Error(f"simbolo no definido: {p}")
            return 0xFFFF   # referencia hacia adelante: se supone absoluta
        raise Error(f"expresion invalida: {p}")

    def es_zp(self, e):
        """Pagina cero solo con numeros o constantes ya definidas < 256."""
        e = e.strip()
        if e.startswith("<") or e.startswith(">"):
            return True
        for p in re.split(r"[+-]", e):
            p = p.strip()
            if not p:
                continue
            if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", p) and p not in self.const:
                return False
        try:
            return 0 <= self.valor(e, False) < 256
        except Error:
            return False

    # --- modo de direccionamiento ---
    def modo(self, mn, op):
        op = op.strip()
        if op == "":
            return ("acc", None) if (mn, "acc") in OPC else ("imp", None)
        if op.upper() == "A":
            return ("acc", None)
        if op.startswith("#"):
            return ("imm", op[1:])
        m = re.fullmatch(r"\((.+),\s*[xX]\)", op)
        if m:
            return ("izx", m.group(1))
        m = re.fullmatch(r"\((.+)\)\s*,\s*[yY]", op)
        if m:
            return ("izy", m.group(1))
        m = re.fullmatch(r"\((.+)\)", op)
        if m:
            return ("ind", m.group(1))
        if mn in ("BCC", "BCS", "BEQ", "BMI", "BNE", "BPL", "BVC", "BVS"):
            return ("rel", op)
        m = re.fullmatch(r"(.+),\s*([xXyY])", op)
        md, e = ("abs", op) if not m else (("abx" if m.group(2).upper() == "X" else "aby"), m.group(1))
        if self.es_zp(e) and (mn, ZP_DE_ABS[md]) in OPC:
            md = ZP_DE_ABS[md]
        return (md, e)

    def textos(self, args):
        """Separa los argumentos de .byte respetando las comillas."""
        res, cur, enc = [], "", False
        for ch in args:
            if ch == '"':
                enc = not enc
                cur += ch
            elif ch == "," and not enc:
                res.append(cur.strip())
                cur = ""
            else:
                cur += ch
        if cur.strip():
            res.append(cur.strip())
        return res

    # --- una pasada ---
    def pasada(self, final):
        self.pc = 0
        self.const = set()     # se reconstruye en cada pasada: mismos tamanos
        salida = {}
        lst = []
        for (arch, n, t) in self.lineas:
            try:
                s = t.split(";", 1)[0].rstrip()
                # quitar ';' dentro de comillas no es necesario en estos programas
                m = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+)$", s)
                if m:
                    self.sim[m.group(1)] = self.valor(m.group(2), final)
                    self.const.add(m.group(1))
                    continue
                m = re.match(r"\s*([A-Za-z_][A-Za-z0-9_]*):(.*)$", s)
                if m:
                    self.sim[m.group(1)] = self.pc
                    s = m.group(2)
                s = s.strip()
                if not s:
                    continue
                pc0 = self.pc
                bytes_ = []
                partes = s.split(None, 1)
                mn = partes[0].upper()
                op = partes[1] if len(partes) > 1 else ""
                if mn == ".ORG":
                    self.pc = self.valor(op, True)
                    continue
                elif mn == ".BYTE":
                    for a in self.textos(op):
                        if a.startswith('"'):
                            bytes_ += [ord(c) for c in a.strip('"')]
                        else:
                            bytes_.append(self.valor(a, final) & 0xFF)
                elif mn == ".WORD":
                    for a in self.textos(op):
                        v = self.valor(a, final) & 0xFFFF
                        bytes_ += [v & 0xFF, v >> 8]
                else:
                    md, e = self.modo(mn, op)
                    if (mn, md) not in OPC:
                        raise Error(f"modo no admitido: {mn} {op}")
                    bytes_.append(OPC[(mn, md)])
                    if md == "rel":
                        dest = self.valor(e, final)
                        d = dest - (self.pc + 2)
                        if final and not -128 <= d <= 127:
                            raise Error("salto relativo fuera de alcance")
                        bytes_.append(d & 0xFF)
                    elif TAM_MODO[md] == 2:
                        v = self.valor(e, final)
                        if final and not 0 <= v <= 255 and md != "imm":
                            raise Error("operando de pagina cero mayor que $FF")
                        bytes_.append(v & 0xFF)
                    elif TAM_MODO[md] == 3:
                        v = self.valor(e, final) & 0xFFFF
                        bytes_ += [v & 0xFF, v >> 8]
                for i, b in enumerate(bytes_):
                    salida[pc0 + i] = b
                self.pc += len(bytes_)
                lst.append(f"{pc0:04X}  {' '.join(f'{b:02X}' for b in bytes_[:4]):<12}{t}")
            except Error as ex:
                raise Error(f"{os.path.basename(arch)}:{n}: {ex}")
        return salida, lst

    def ensamblar(self, ruta):
        self.leer(ruta)
        self.pasada(False)
        return self.pasada(True)


def vhdl_rom(datos, base, tam, ruta):
    lineas = [
        "-- rom65_contenido.vhd : contenido de la ROM de la computadora 6502.",
        "-- Generado por herramientas/asm65.py. No editar a mano.",
        "library ieee;",
        "use ieee.std_logic_1164.all;",
        "use work.mem_pkg.all;",
        "",
        "package rom65_contenido_pkg is",
        f"  constant ROM65_BASE : natural := 16#{base:04X}#;",
        f"  constant ROM65 : byte_array(0 to {tam - 1}) := (",
    ]
    vals = [datos.get(base + i, 0xFF) for i in range(tam)]
    for i in range(0, tam, 16):
        fila = ", ".join(f'x"{b:02X}"' for b in vals[i:i + 16])
        lineas.append(f"    {fila}{',' if i + 16 < tam else ''}   -- {base + i:04X}")
    lineas += ["  );", "end package;", ""]
    with open(ruta, "w", encoding="ascii") as f:
        f.write("\n".join(lineas))


def texto_monitor(datos, ruta, por_linea=16):
    """Escribe los bytes como lineas 'aaaa: hh hh ...' para pegarlas en el
    monitor (cada bloque contiguo empieza en su propia linea)."""
    lineas = []
    dirs = sorted(datos)
    i = 0
    while i < len(dirs):
        ini = dirs[i]
        fila = [datos[ini]]
        i += 1
        while i < len(dirs) and dirs[i] == ini + len(fila) and len(fila) < por_linea:
            fila.append(datos[dirs[i]])
            i += 1
        lineas.append(f"{ini:04X}: " + " ".join(f"{b:02X}" for b in fila))
    with open(ruta, "w", encoding="ascii", newline="\n") as f:
        f.write("\n".join(lineas) + "\n")
    return len(lineas)


def main():
    p = argparse.ArgumentParser(description="Ensamblador de 6502")
    p.add_argument("fuente")
    p.add_argument("-o", "--bin", help="binario de salida (de base a base+tam-1)")
    p.add_argument("--vhdl", help="paquete VHDL con el contenido de la ROM")
    p.add_argument("--lst", help="listado")
    p.add_argument("--monitor", help="texto 'aaaa: hh hh ...' para pegar en el monitor")
    p.add_argument("--base", default="E000", help="direccion inicial del .bin/.vhd (hex)")
    p.add_argument("--tam", type=int, default=8192)
    a = p.parse_args()
    base = int(a.base, 16)
    try:
        datos, lst = Ensamblador().ensamblar(a.fuente)
    except Error as ex:
        sys.exit(f"Error: {ex}")
    if a.bin or a.vhdl:
        fuera = [d for d in datos if not base <= d < base + a.tam]
        if fuera:
            sys.exit(f"Error: hay bytes fuera de {base:04X}-{base + a.tam - 1:04X} (p. ej. {fuera[0]:04X})")
    if a.bin:
        with open(a.bin, "wb") as f:
            f.write(bytes(datos.get(base + i, 0xFF) for i in range(a.tam)))
    if a.vhdl:
        vhdl_rom(datos, base, a.tam, a.vhdl)
    if a.lst:
        with open(a.lst, "w", encoding="utf-8") as f:
            f.write("\n".join(lst) + "\n")
    if a.monitor:
        n = texto_monitor(datos, a.monitor)
        print(f"{a.monitor}: {n} lineas para pegar en el monitor")
    if datos:
        print(f"{len(datos)} bytes ensamblados (${min(datos):04X}-${max(datos):04X})")
    else:
        print("0 bytes ensamblados")


if __name__ == "__main__":
    main()
