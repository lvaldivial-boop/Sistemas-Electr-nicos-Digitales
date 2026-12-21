#!/usr/bin/env python3
"""emu6502.py : simulador de la computadora 6502 del FPGA (practica W).

Ejecuta un binario de 8 KB cargado en $E000-$FFFF con 16 KB de RAM en
$0000-$3FFF, la ACIA en $7F80 y la VIA en $7FC0 (el mismo mapa que el
nucleo.vhd de la practica W, incluido el temporizador T1 con IRQ). Emula las
151 instrucciones documentadas del 6502, el modo decimal, BRK e IRQ, y cuenta
los ciclos de reloj de cada instruccion (sirve para calcular retardos).

Entrada por la ACIA:
  --entrada "texto\\r"   teclas (admite \\r, \\n, \\x41 ...)
  --archivo prog.txt    agrega el contenido de un archivo (p. ej. la salida
                        --monitor de asm65.py); los saltos de linea se envian
                        como CR LF, igual que miniterm al pegar
Sin --baudios cada byte esta disponible en cuanto el programa lo pide. Con
--baudios los bytes llegan al ritmo real del puerto serie y se guardan en la
cola de recepcion de --cola bytes (como en el FPGA); si la cola se llena se
reportan los bytes perdidos. Lo mismo para la transmision (cola de 32).

Uso:
  python3 emu6502.py hola_fpga.bin --entrada "ab\\r" --ciclos 300000
  python3 emu6502.py monitor_fpga.bin --archivo luces.txt --entrada "G 0300\\r" \\
          --baudios 115200 --ciclos 30000000
"""
import argparse
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from asm65 import OPC, CICLOS, PAGINA  # noqa: E402

DECO = {v: k for k, v in OPC.items()}
SALTOS = {"BCC", "BCS", "BEQ", "BNE", "BMI", "BPL", "BVC", "BVS"}


class Maquina:
    def __init__(self, rom, entrada=b"", sw=0, ciclos_byte=0, cola_rx=64, inicio=0):
        self.ram = bytearray(0x4000)
        self.rom = rom
        self.pend = list(entrada)          # bytes que aun no llegan
        self.cola = []                     # cola de recepcion
        self.cola_rx = cola_rx
        self.ciclos_byte = ciclos_byte     # 0 = llegada inmediata
        self.prox = inicio                 # ciclo en que llega el siguiente byte
        self.perdidos = 0
        self.tx_cola = 0                   # bytes en la cola de transmision
        self.tx_prox = 0
        self.salida = bytearray()
        self.orb = self.ora = self.ddrb = self.ddra = 0
        self.t1 = 0xFFFF            # contador T1
        self.t1l = 0xFFFF           # latch T1
        self.t1arm = 0
        self.acr = self.ifr6 = self.ier6 = 0
        self.irqs = 0
        self.sw = sw
        self.a = self.x = self.y = 0
        self.s = 0xFD
        self.n = self.v = self.d = self.z = self.c = 0
        self.i = 1
        self.pc = self.rd16(0xFFFC)
        self.ciclos = 0
        self.extra = 0

    # --- puerto serie con tiempos ---
    def tiempo(self):
        if self.ciclos_byte == 0:
            while self.pend and len(self.cola) < 1:
                self.cola.append(self.pend.pop(0))
            self.tx_cola = 0
            return
        while self.pend and self.prox <= self.ciclos:
            b = self.pend.pop(0)
            if len(self.cola) < self.cola_rx:
                self.cola.append(b)
            else:
                self.perdidos += 1
            self.prox += self.ciclos_byte
        while self.tx_cola and self.tx_prox <= self.ciclos:
            self.tx_cola -= 1
            self.tx_prox += self.ciclos_byte

    # --- mapa de memoria ---
    def rd(self, d):
        d &= 0xFFFF
        if d < 0x4000:
            return self.ram[d]
        if d >= 0xE000:
            return self.rom[d - 0xE000]
        if d == 0x7F80:                       # ACIA datos
            return self.cola.pop(0) if self.cola else 0
        if d == 0x7F81:                       # ACIA estado: bit 4 TDRE, bit 3 RDRF
            return (0x10 if self.tx_cola < 32 else 0) | (0x08 if self.cola else 0)
        if d == 0x7FC0:
            return self.orb
        if d == 0x7FC1:
            return (self.ora & self.ddra) | (self.sw & ~self.ddra & 0xFF)
        if d == 0x7FC2:
            return self.ddrb
        if d == 0x7FC3:
            return self.ddra
        if d == 0x7FC4:
            self.ifr6 = 0
            return self.t1 & 0xFF
        if d == 0x7FC5:
            return self.t1 >> 8
        if d == 0x7FC6:
            return self.t1l & 0xFF
        if d == 0x7FC7:
            return self.t1l >> 8
        if d == 0x7FCB:
            return self.acr
        if d == 0x7FCD:
            return ((self.ifr6 & self.ier6) << 7) | (self.ifr6 << 6)
        if d == 0x7FCE:
            return 0x80 | (self.ier6 << 6)
        return 0xFF

    def wr(self, d, v):
        d &= 0xFFFF
        v &= 0xFF
        if d < 0x4000:
            self.ram[d] = v
        elif d == 0x7F80:
            self.salida.append(v)
            if self.ciclos_byte:
                if self.tx_cola == 0:
                    self.tx_prox = self.ciclos + self.ciclos_byte
                self.tx_cola += 1
        elif d == 0x7FC0:
            self.orb = v
        elif d == 0x7FC1:
            self.ora = v
        elif d == 0x7FC2:
            self.ddrb = v
        elif d == 0x7FC3:
            self.ddra = v
        elif d in (0x7FC4, 0x7FC6):
            self.t1l = (self.t1l & 0xFF00) | v
        elif d == 0x7FC5:
            self.t1l = (v << 8) | (self.t1l & 0xFF)
            self.t1 = self.t1l
            self.ifr6 = 0
            self.t1arm = 1
        elif d == 0x7FC7:
            self.t1l = (v << 8) | (self.t1l & 0xFF)
            self.ifr6 = 0
        elif d == 0x7FCB:
            self.acr = v
        elif d == 0x7FCD:
            if v & 0x40:
                self.ifr6 = 0
        elif d == 0x7FCE:
            if v & 0x40:
                self.ier6 = v >> 7

    def rd16(self, d):
        return self.rd(d) | (self.rd(d + 1) << 8)

    # --- pila y banderas ---
    def push(self, v):
        self.wr(0x100 + self.s, v)
        self.s = (self.s - 1) & 0xFF

    def pull(self):
        self.s = (self.s + 1) & 0xFF
        return self.rd(0x100 + self.s)

    def nz(self, v):
        v &= 0xFF
        self.n = v >> 7
        self.z = int(v == 0)
        return v

    def p(self, b=1):
        return ((self.n << 7) | (self.v << 6) | 0x20 | (b << 4) | (self.d << 3)
                | (self.i << 2) | (self.z << 1) | self.c)

    def set_p(self, v):
        self.n, self.v = (v >> 7) & 1, (v >> 6) & 1
        self.d, self.i, self.z, self.c = (v >> 3) & 1, (v >> 2) & 1, (v >> 1) & 1, v & 1

    # --- direccion efectiva ---
    def dir_ef(self, md):
        pc = self.pc
        if md == "imm":
            self.pc += 1
            return pc
        if md == "zp":
            self.pc += 1
            return self.rd(pc)
        if md == "zpx":
            self.pc += 1
            return (self.rd(pc) + self.x) & 0xFF
        if md == "zpy":
            self.pc += 1
            return (self.rd(pc) + self.y) & 0xFF
        if md == "abs":
            self.pc += 2
            return self.rd16(pc)
        if md in ("abx", "aby"):
            self.pc += 2
            b = self.rd16(pc)
            e = (b + (self.x if md == "abx" else self.y)) & 0xFFFF
            self.extra = int((b ^ e) & 0xFF00 != 0)
            return e
        if md == "izy":
            self.pc += 1
            z = self.rd(pc)
            b = self.rd(z) | (self.rd((z + 1) & 0xFF) << 8)
            e = (b + self.y) & 0xFFFF
            self.extra = int((b ^ e) & 0xFF00 != 0)
            return e
        if md == "izx":
            self.pc += 1
            z = (self.rd(pc) + self.x) & 0xFF
            return self.rd(z) | (self.rd((z + 1) & 0xFF) << 8)
        if md == "ind":                      # con el error de pagina del 6502 NMOS
            self.pc += 2
            p = self.rd16(pc)
            return self.rd(p) | (self.rd((p & 0xFF00) | ((p + 1) & 0xFF)) << 8)
        raise ValueError(md)

    # --- suma y resta (binario y decimal) ---
    def adc(self, m):
        if not self.d:
            r = self.a + m + self.c
            self.v = int(((self.a ^ r) & (m ^ r) & 0x80) != 0)
            self.c = r >> 8
            self.a = self.nz(r)
            return
        lo = (self.a & 0x0F) + (m & 0x0F) + self.c
        hi = (self.a >> 4) + (m >> 4)
        if lo > 9:
            lo += 6
            hi += 1
        bin_ = (self.a + m + self.c) & 0xFF
        self.v = int(((self.a ^ (hi << 4)) & (m ^ (hi << 4)) & 0x80) != 0)
        if hi > 9:
            hi += 6
        self.c = int(hi > 15)
        r = ((hi << 4) | (lo & 0x0F)) & 0xFF
        self.z = int(bin_ == 0)
        self.n = r >> 7
        self.a = r

    def sbc(self, m):
        if not self.d:
            self.adc(m ^ 0xFF)
            return
        b = 1 - self.c
        r = self.a - m - b
        self.v = int(((self.a ^ m) & (self.a ^ r) & 0x80) != 0)
        lo = (self.a & 0x0F) - (m & 0x0F) - b
        hi = (self.a >> 4) - (m >> 4)
        if lo < 0:
            lo -= 6
            hi -= 1
        if hi < 0:
            hi -= 6
        self.c = int(r >= 0)
        self.nz(r)
        self.a = ((hi << 4) | (lo & 0x0F)) & 0xFF

    def temporizador(self, n):
        """Avanza T1 n ciclos (como en el nucleo: periodo continuo = latch + 1)."""
        while n > 0:
            if self.t1 >= n:
                self.t1 -= n
                return
            n -= self.t1 + 1                     # llega a 0 y en el ciclo siguiente se recarga
            if self.t1arm:
                self.ifr6 = 1
                if not (self.acr & 0x40):
                    self.t1arm = 0
            self.t1 = self.t1l if self.acr & 0x40 else 0xFFFF

    def paso(self):
        antes = self.ciclos
        self._paso()
        self.temporizador(self.ciclos - antes)
        if self.ifr6 and self.ier6 and not self.i:      # IRQ del T1
            self.push(self.pc >> 8); self.push(self.pc & 0xFF); self.push(self.p(0))
            self.i = 1
            self.pc = self.rd16(0xFFFE)
            self.ciclos += 7
            self.irqs += 1
            self.temporizador(7)

    def _paso(self):
        self.tiempo()
        op = self.rd(self.pc)
        if op not in DECO:
            raise RuntimeError(f"codigo de operacion no documentado {op:02X} en {self.pc:04X}")
        mn, md = DECO[op]
        self.pc = (self.pc + 1) & 0xFFFF
        self.extra = 0
        self.ciclos += CICLOS[op]
        if md == "rel":
            d = self.rd(self.pc)
            self.pc = (self.pc + 1) & 0xFFFF
            cond = {"BCC": not self.c, "BCS": self.c, "BEQ": self.z, "BNE": not self.z,
                    "BMI": self.n, "BPL": not self.n, "BVC": not self.v, "BVS": self.v}[mn]
            if cond:
                dest = (self.pc + (d - 256 if d > 127 else d)) & 0xFFFF
                self.ciclos += 1 + int((dest ^ self.pc) & 0xFF00 != 0)
                self.pc = dest
            return
        if md in ("imp", "acc"):
            if mn == "ASL": self.c = self.a >> 7; self.a = self.nz(self.a << 1)
            elif mn == "LSR": self.c = self.a & 1; self.a = self.nz(self.a >> 1)
            elif mn == "ROL": c = self.c; self.c = self.a >> 7; self.a = self.nz((self.a << 1) | c)
            elif mn == "ROR": c = self.c; self.c = self.a & 1; self.a = self.nz((self.a >> 1) | (c << 7))
            elif mn == "CLC": self.c = 0
            elif mn == "SEC": self.c = 1
            elif mn == "CLD": self.d = 0
            elif mn == "SED": self.d = 1
            elif mn == "CLI": self.i = 0
            elif mn == "SEI": self.i = 1
            elif mn == "CLV": self.v = 0
            elif mn == "DEX": self.x = self.nz(self.x - 1)
            elif mn == "DEY": self.y = self.nz(self.y - 1)
            elif mn == "INX": self.x = self.nz(self.x + 1)
            elif mn == "INY": self.y = self.nz(self.y + 1)
            elif mn == "TAX": self.x = self.nz(self.a)
            elif mn == "TAY": self.y = self.nz(self.a)
            elif mn == "TXA": self.a = self.nz(self.x)
            elif mn == "TYA": self.a = self.nz(self.y)
            elif mn == "TSX": self.x = self.nz(self.s)
            elif mn == "TXS": self.s = self.x
            elif mn == "PHA": self.push(self.a)
            elif mn == "PHP": self.push(self.p(1))
            elif mn == "PLA": self.a = self.nz(self.pull())
            elif mn == "PLP": self.set_p(self.pull())
            elif mn == "RTS": self.pc = ((self.pull() | (self.pull() << 8)) + 1) & 0xFFFF
            elif mn == "RTI": self.set_p(self.pull()); self.pc = self.pull() | (self.pull() << 8)
            elif mn == "NOP": pass
            elif mn == "BRK":
                r = (self.pc + 1) & 0xFFFF
                self.push(r >> 8); self.push(r & 0xFF); self.push(self.p(1))
                self.i = 1
                self.pc = self.rd16(0xFFFE)
            else: raise RuntimeError(mn)
            return
        ea = self.dir_ef(md)
        if op in PAGINA:
            self.ciclos += self.extra
        if mn == "JMP": self.pc = ea
        elif mn == "JSR":
            r = (self.pc - 1) & 0xFFFF
            self.push(r >> 8); self.push(r & 0xFF); self.pc = ea
        elif mn == "LDA": self.a = self.nz(self.rd(ea))
        elif mn == "LDX": self.x = self.nz(self.rd(ea))
        elif mn == "LDY": self.y = self.nz(self.rd(ea))
        elif mn == "STA": self.wr(ea, self.a)
        elif mn == "STX": self.wr(ea, self.x)
        elif mn == "STY": self.wr(ea, self.y)
        elif mn == "AND": self.a = self.nz(self.a & self.rd(ea))
        elif mn == "ORA": self.a = self.nz(self.a | self.rd(ea))
        elif mn == "EOR": self.a = self.nz(self.a ^ self.rd(ea))
        elif mn in ("CMP", "CPX", "CPY"):
            r = {"CMP": self.a, "CPX": self.x, "CPY": self.y}[mn]
            m = self.rd(ea)
            self.c = int(r >= m); self.nz(r - m)
        elif mn == "BIT":
            m = self.rd(ea); self.n = m >> 7; self.v = (m >> 6) & 1; self.z = int((self.a & m) == 0)
        elif mn == "ADC": self.adc(self.rd(ea))
        elif mn == "SBC": self.sbc(self.rd(ea))
        elif mn in ("INC", "DEC"):
            self.wr(ea, self.nz(self.rd(ea) + (1 if mn == "INC" else -1)))
        elif mn in ("ASL", "LSR", "ROL", "ROR"):
            m = self.rd(ea)
            c = self.c
            if mn == "ASL": self.c = m >> 7; m = m << 1
            elif mn == "LSR": self.c = m & 1; m = m >> 1
            elif mn == "ROL": self.c = m >> 7; m = (m << 1) | c
            else: self.c = m & 1; m = (m >> 1) | (c << 7)
            self.wr(ea, self.nz(m))
        else:
            raise RuntimeError(mn)


def main():
    p = argparse.ArgumentParser(description="Simulador 6502 (mapa de la practica W)")
    p.add_argument("binario")
    p.add_argument("--entrada", default="", help="teclas (admite \\r)")
    p.add_argument("--archivo", action="append", default=[],
                   help="agrega a la entrada el contenido de un archivo (se puede repetir)")
    p.add_argument("--despues", default="", help="teclas que se envian despues de los archivos")
    p.add_argument("--ciclos", type=int, default=2_000_000)
    p.add_argument("--sw", default="00", help="valor de los switches (hex)")
    p.add_argument("--baudios", type=int, default=0, help="0 = sin tiempos del puerto serie")
    p.add_argument("--mhz", type=float, default=10.0, help="reloj del procesador (MHz)")
    p.add_argument("--cola", type=int, default=64, help="bytes de la cola de recepcion")
    p.add_argument("--inicio", type=int, default=200_000, help="ciclo en que empieza a llegar la entrada")
    a = p.parse_args()
    rom = open(a.binario, "rb").read()
    if len(rom) != 8192:
        sys.exit("El binario debe medir 8192 bytes ($E000-$FFFF)")
    ent = a.entrada.encode().decode("unicode_escape").encode("latin-1")
    for ruta in a.archivo:
        texto = open(ruta, encoding="latin-1").read().replace("\r\n", "\n")
        ent += texto.replace("\n", "\r\n").encode("latin-1")
    ent += a.despues.encode().decode("unicode_escape").encode("latin-1")
    cb = round(a.mhz * 1e6 * 10 / a.baudios) if a.baudios else 0
    m = Maquina(rom, ent, int(a.sw, 16), cb, a.cola, a.inicio if a.baudios else 0)
    try:
        while m.ciclos < a.ciclos:
            m.paso()
    except RuntimeError as ex:
        print("ALTO:", ex)
    print("Salida ACIA:")
    print(m.salida.decode("latin-1").replace("\r", ""))
    print(f"Puerto B (LED): {m.orb:08b}   ciclos: {m.ciclos}   "
          f"A={m.a:02X} X={m.x:02X} Y={m.y:02X} S={m.s:02X} PC={m.pc:04X}")
    if a.baudios:
        print(f"Bytes sin entregar: {len(m.pend)}   perdidos por cola llena: {m.perdidos}")


if __name__ == "__main__":
    main()
