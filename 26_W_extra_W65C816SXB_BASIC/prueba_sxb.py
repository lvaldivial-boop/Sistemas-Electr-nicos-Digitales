#!/usr/bin/env python3
"""prueba_sxb.py : corre basic_sxb.bin en un modelo de la W65C816SXB
(64 KB de RAM y el FT245R en la VIA $7FE0) y escribe lo que saldria en la terminal."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from emu6502 import Maquina

class SXB(Maquina):
    def __init__(self, binario, base, entrada):
        self.ram64 = bytearray(0x10000)
        self.ram64[base:base+len(binario)] = binario
        self.ram64[0xFFFC] = base & 0xFF; self.ram64[0xFFFD] = base >> 8
        super().__init__(bytes(0x2000), entrada=b"")
        self.ent = list(entrada); self.sal = bytearray()
        self.uorb = 0; self.uora = 0; self.lat = 0xFF
        self.pc = base
    def rd(self, d):
        d &= 0xFFFF
        if d == 0x7FE0:
            return (self.uorb & 0x0C) | (0 if self.ent else 2)
        if d == 0x7FE1:
            return self.lat
        return self.ram64[d]
    def wr(self, d, v):
        d &= 0xFFFF; v &= 0xFF
        if d == 0x7FE0:
            if (self.uorb & 4) and not (v & 4): self.sal.append(self.uora)
            if (self.uorb & 8) and not (v & 8) and self.ent: self.lat = self.ent.pop(0)
            self.uorb = v; return
        if d == 0x7FE1: self.uora = v; return
        self.ram64[d] = v
    def rd16(self, d):
        return self.rd(d) | (self.rd(d+1) << 8)

def correr(entrada, ciclos=200_000_000, bas=None):
    b = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'basic_sxb.bin'), 'rb').read()
    ent = b""
    if bas: ent += open(bas, 'rb').read().replace(b'\r\n', b'\n').replace(b'\n', b'\r')
    ent += entrada.encode().replace(b'\n', b'\r')
    m = SXB(b, 0x0800, ent)
    while m.ciclos < ciclos:
        m.paso()
        if not m.ent and m.pc in (m.idle,) : break
    return m

if __name__ == '__main__':
    pass

def sesion(texto, bas=None, ciclos=400_000_000):
    import re
    lst = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'basic_sxb.lst')).read()
    inraw = int(re.search(r'^([0-9A-F]{4}) .*INRAW:', lst, re.M).group(1), 16)
    b = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'basic_sxb.bin'), 'rb').read()
    ent = b""
    if bas:
        ent += open(bas, 'rb').read().replace(b'\r\n', b'\n').replace(b'\n', b'\r')
    ent += texto.encode().replace(b'\n', b'\r')
    m = SXB(b, 0x0800, ent)
    while m.ciclos < ciclos:
        m.paso()
        if not m.ent and m.pc == inraw:
            break
    return m.sal.decode('latin1'), m.ciclos

if __name__ == '__main__':
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('--bas'); ap.add_argument('--entrada', default='')
    a = ap.parse_args()
    s, c = sesion(a.entrada.replace('\\r', '\r'), a.bas)
    print(s); print(f"[{c} ciclos = {c/8e6:.2f} s a 8 MHz]")
