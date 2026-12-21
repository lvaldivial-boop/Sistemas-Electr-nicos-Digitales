# -*- coding: utf-8 -*-
"""
Simulador ciclo a ciclo de la microarquitectura (mismo comportamiento que el
VHDL) y emulador de referencia a nivel instrucción del 68HC11.  Sirve para
verificar el microprograma antes de sintetizar.

    python3 simulador.py            -> corre todas las pruebas
    python3 simulador.py prog.asm   -> ejecuta un programa y muestra la traza
"""
import random
import sys
from microcodigo import (construye_completo, POS, FTE, FDIR, USEL, UOP,
                         CONTINUA, SALTO_COND, TRANSFORMACION, SALTO_INT)
from isa import ISA
from ensamblador import ensambla, imagen

ME, MAPA2, AV = construye_completo()
ROM = [0] * 4096
for _d, _w in ME.rom.items():
    ROM[_d] = ME.empaqueta(_w)
FETCH1 = ME.etq['FETCH1']


def campo(v, n):
    b, a = POS[n]
    return (v >> b) & ((1 << a) - 1)


DEC = [None] * 4096


def decod(p):
    if DEC[p] is None:
        DEC[p] = {n: campo(ROM[p], n) for n in POS}
    return DEC[p]


class Memoria:
    def __init__(self, img):
        self.tam = len(img)
        self.m = list(img)

    def lee(self, d):
        return self.m[d % self.tam]

    def escribe(self, d, v):
        self.m[d % self.tam] = v & 0xFF


FL = 'CVZNIHXS'   # bit 0..7


def ccr_byte(f):
    return sum(f[k] << i for i, k in enumerate(FL))


def upa(op, S, R, cin):
    H = 0
    C = 0
    V = 0
    if op == UOP['ADD']:
        t = S + R + cin
        F = t & 0xFF
        C = t >> 8
        H = (((S & 15) + (R & 15) + cin) >> 4) & 1
        V = int(((S ^ F) & (R ^ F) & 0x80) != 0)
    elif op == UOP['SUB']:
        t = S - R - cin
        F = t & 0xFF
        C = int(t < 0)
        V = int(((S ^ R) & (S ^ F) & 0x80) != 0)
    elif op == UOP['AND']:
        F = S & R
    elif op == UOP['OR']:
        F = S | R
    elif op == UOP['EOR']:
        F = S ^ R
    elif op == UOP['COM']:
        F = (~S) & 0xFF
        C = 1
    elif op == UOP['NEG']:
        F = (-S) & 0xFF
        C = int(S != 0)
        V = int(S == 0x80)
    elif op == UOP['INC']:
        F = (S + 1) & 0xFF
        V = int(S == 0x7F)
    elif op == UOP['DEC']:
        F = (S - 1) & 0xFF
        V = int(S == 0x80)
    elif op in (UOP['ASL'], UOP['LSR'], UOP['ROL'], UOP['ROR'], UOP['ASR']):
        if op == UOP['ASL']:
            C, F = S >> 7, (S << 1) & 0xFF
        elif op == UOP['ROL']:
            C, F = S >> 7, ((S << 1) | cin) & 0xFF
        elif op == UOP['LSR']:
            C, F = S & 1, S >> 1
        elif op == UOP['ROR']:
            C, F = S & 1, (cin << 7) | (S >> 1)
        else:
            C, F = S & 1, (S & 0x80) | (S >> 1)
        V = (F >> 7) ^ C
    else:  # PASS
        F = S
    return F, dict(H=H, N=F >> 7, Z=int(F == 0), V=V, C=C)


# ====================================================================== microarquitectura
class MicroCPU:
    def __init__(self, mem):
        self.mem = mem
        self.A = self.B = 0
        self.X = self.Y = self.SP = self.PC = self.RA = self.AR = 0
        self.f = {k: 0 for k in FL}
        self.Yr = self.Qr = self.cnt = 0
        self.uf = dict(H=0, N=0, Z=0, V=0, C=0)
        self.P = 0
        self.pag2 = 0
        self.IR = 0
        self.irq_p = self.xirq_p = 0
        self.ciclos = 0
        self.visito_av = False

    def irq(self):
        self.irq_p = 1

    def xirq(self):
        self.xirq_p = 1

    def paso(self):
        w = decod(self.P)
        fd = w['FDIR']
        bai = {0: self.PC, 1: self.X, 2: self.Y, 3: self.SP, 4: self.RA,
               5: 0xFFF0 | w['VEC']}.get(fd, 0)
        din = self.mem.lee(self.AR)
        ft = w['FTE']
        bd = w['BD']
        bdi = {0: 0, 1: self.A, 2: self.B, 3: (self.A << 8) | self.B, 4: self.X,
               5: self.Y, 6: self.SP, 7: self.PC, 8: self.RA,
               9: (din << 8) if bd else din, 10: self.Yr, 11: self.Yr << 8,
               12: ccr_byte(self.f), 13: self.Qr,
               14: din | (0xFF00 if din & 0x80 else 0)}.get(ft, 0)
        D = bdi & 0xFF
        DH = (bdi >> 8) & 0xFF
        R, S = {0: (D, self.A), 1: (D, self.B), 2: (self.B, self.A), 3: (self.B, self.Yr),
                4: (0, D), 5: (self.A, self.B), 6: (self.Qr, D), 7: (self.Qr, DH),
                8: (self.B, D), 9: (self.A, DH), 10: (DH, self.A)}.get(w['USEL'], (0, 0))
        cin = (0, 1, self.f['C'], self.uf['C'])[w['SELMUX']]
        F, fl = upa(w['UOP'], S, R, cin)
        f = self.f
        INT = int((self.xirq_p and not f['X']) or (self.irq_p and not f['I']))
        av = AV['XIRQ'] if (self.xirq_p and not f['X']) else AV['IRQ']
        am = MAPA2[D] if self.pag2 else (D << 4)
        pr = w['PRUEBA']
        var = {0: 0, 1: f['C'], 2: f['V'], 3: f['Z'], 4: f['N'], 5: f['C'] | f['Z'],
               6: f['V'] ^ f['N'], 7: f['Z'] | (f['V'] ^ f['N']), 8: self.Yr >> 7,
               9: INT, 10: self.Qr & 1, 11: int(self.cnt == 7)}.get(pr, 0)
        cc = 0 if var == w['VF'] else 1
        upc = (self.P + 1) & 0xFFF
        ins = w['INSTR']
        if ins == CONTINUA:
            nxt = upc
        elif ins == SALTO_COND:
            nxt = w['LIGA'] if cc == 0 else upc
        elif ins == TRANSFORMACION:
            nxt = am
        else:
            nxt = av if cc == 0 else upc
        if ins == SALTO_INT and cc == 0:
            self.visito_av = 'XIRQ' if av == AV['XIRQ'] else 'IRQ'
        # ---------------- actualizaciones (flanco de reloj)
        if w['AS'] and w['ESC']:
            self.mem.escribe(self.AR, (bdi >> 8) if bd else bdi)
        elif w['AS'] and hasattr(self.mem, 'acceso_lectura'):
            self.mem.acceso_lectura(self.AR)      # efectos de leer (p. ej. SCDR)
        nAR = bai if w['CBD'] else self.AR

        def r16(v, c):
            return {0: v, 1: v + 1, 2: v - 1, 3: (v & 0xFF00) | (bdi & 0xFF),
                    4: (bdi & 0xFF00) | (v & 0xFF), 5: bdi, 6: 0, 7: v + bai}[c] & 0xFFFF

        def r8(v, c):
            return {0: v, 1: bdi & 0xFF, 2: (bdi >> 8) & 0xFF, 3: v}[c]
        nPC, nSP = r16(self.PC, w['CPC']), r16(self.SP, w['CSP'])
        nX, nY, nRA = r16(self.X, w['CX']), r16(self.Y, w['CY']), r16(self.RA, w['CRA'])
        nA, nB = r8(self.A, w['CA']), r8(self.B, w['CB'])
        b = lambda i: (bdi >> i) & 1
        nf = dict(f)
        nf['C'] = {0: f['C'], 1: 0, 2: 1, 3: self.uf['C'], 4: b(0), 5: b(7)}.get(w['FC'], f['C'])
        nf['V'] = {0: f['V'], 1: 0, 2: 1, 3: self.uf['V'], 4: b(1),
                   5: f['N'] ^ f['C']}.get(w['FV'], f['V'])
        nf['Z'] = {0: f['Z'], 1: 0, 2: 1, 3: self.uf['Z'], 4: b(2),
                   5: int(bdi & 0xFFFF == 0), 6: int(bdi & 0xFF == 0)}.get(w['FZ'], f['Z'])
        nf['N'] = {0: f['N'], 1: 0, 2: 1, 3: self.uf['N'], 4: b(3), 5: b(15),
                   6: b(7)}.get(w['FN'], f['N'])
        nf['H'] = {0: f['H'], 1: self.uf['H'], 2: b(5)}.get(w['FH'], f['H'])
        nf['I'] = {0: f['I'], 1: 0, 2: 1, 3: b(4)}[w['FI']]
        nf['X'] = {0: f['X'], 1: 0, 2: 1, 3: b(6) & f['X']}[w['FX']]
        nf['S'] = {0: f['S'], 1: 0, 2: 1, 3: b(7)}[w['FS']]
        nYr, nQr, nuf = self.Yr, self.Qr, dict(self.uf)
        if w['HAB']:
            nYr, nuf = F, fl
        elif w['UQ'] == 2:
            nYr = (self.uf['C'] << 7) | (self.Yr >> 1)
            nuf['C'] = 0
        if w['UQ'] == 1:
            nQr = F
        elif w['UQ'] == 2:
            nQr = ((self.Yr & 1) << 7) | (self.Qr >> 1)
        ncnt = {0: self.cnt, 1: 0, 2: (self.cnt + 1) & 7}.get(w['UCNT'], self.cnt)
        npag2 = 1 if w['PAG2'] else (0 if ins == TRANSFORMACION else self.pag2)
        if ins == TRANSFORMACION:
            self.IR = D
        if w['UCI'] & 1:
            self.irq_p = 0
        if w['UCI'] & 2:
            self.xirq_p = 0
        (self.AR, self.PC, self.SP, self.X, self.Y, self.RA, self.A, self.B, self.f,
         self.Yr, self.Qr, self.uf, self.cnt, self.pag2) = (
            nAR, nPC, nSP, nX, nY, nRA, nA, nB, nf, nYr, nQr, nuf, ncnt, npag2)
        self.P = nxt
        self.ciclos += 1

    def instruccion(self, limite=500):
        """Ejecuta hasta llegar de nuevo a FETCH1 (fin de instrucción)."""
        self.visito_av = False
        self.paso()
        n = 1
        while self.P != FETCH1:
            self.paso()
            n += 1
            if n > limite:
                raise RuntimeError('microprograma atorado en %03X' % self.P)
        return n

    def estado(self):
        return dict(A=self.A, B=self.B, X=self.X, Y=self.Y, SP=self.SP, PC=self.PC,
                    CCR=ccr_byte(self.f))


# ====================================================================== referencia ISA
OPS1 = {e['op']: e for e in ISA if e['pag'] == 1}
OPS2 = {e['op']: e for e in ISA if e['pag'] == 2}


class RefCPU:
    def __init__(self, mem):
        self.mem = mem
        self.A = self.B = self.X = self.Y = self.SP = 0
        self.f = {k: 0 for k in FL}
        self.f.update(I=1, X=1, S=1)
        self.PC = (mem.lee(0xFFFE) << 8) | mem.lee(0xFFFF)

    def lee(self, d):
        v = self.mem.lee(d & 0xFFFF)
        if hasattr(self.mem, 'acceso_lectura'):
            self.mem.acceso_lectura(d & 0xFFFF)
        return v

    def lee16(self, d):
        return (self.lee(d) << 8) | self.lee(d + 1)

    def esc(self, d, v):
        self.mem.escribe(d & 0xFFFF, v)

    def sig(self):
        v = self.lee(self.PC)
        self.PC = (self.PC + 1) & 0xFFFF
        return v

    def sig16(self):
        h = self.sig()
        return (h << 8) | self.sig()

    def push(self, v):
        self.esc(self.SP, v)
        self.SP = (self.SP - 1) & 0xFFFF

    def pull(self):
        self.SP = (self.SP + 1) & 0xFFFF
        return self.lee(self.SP)

    def nz8(self, v):
        self.f['N'] = v >> 7
        self.f['Z'] = int(v == 0)

    def nz16(self, v):
        self.f['N'] = v >> 15
        self.f['Z'] = int(v == 0)
        self.f['V'] = 0

    def ea(self, modo):
        if modo == 'DIR':
            return self.sig()
        if modo == 'EXT':
            return self.sig16()
        if modo == 'IDX':
            return (self.X + self.sig()) & 0xFFFF
        raise ValueError(modo)

    def get_r(self, r):
        return {'D': (self.A << 8) | self.B, 'X': self.X, 'Y': self.Y, 'SP': self.SP}[r]

    def set_r(self, r, v):
        v &= 0xFFFF
        if r == 'D':
            self.A, self.B = v >> 8, v & 0xFF
        else:
            setattr(self, r, v)

    def apila_todo(self):
        for v in (self.PC & 0xFF, self.PC >> 8, self.Y & 0xFF, self.Y >> 8,
                  self.X & 0xFF, self.X >> 8, self.A, self.B, ccr_byte(self.f)):
            self.push(v)

    def trampa(self, vec, xbit=False):
        self.apila_todo()
        self.f['I'] = 1
        if xbit:
            self.f['X'] = 1
        self.PC = self.lee16(vec)

    def paso(self):
        f = self.f
        op = self.sig()
        if op == 0x18:
            op2 = self.sig()
            e = OPS2.get(op2)
        else:
            e = OPS1.get(op)
        if e is None:
            raise RuntimeError('opcode no implementado %02X' % op)
        cl, mn, modo = e['clase'], e['mn'], e['modo']
        if cl == 'ALU8':
            acc = e['acc']
            o = e['oper']
            av = getattr(self, acc)
            if o == 'STA':
                d = self.ea(modo)
                self.esc(d, av)
                self.nz8(av)
                f['V'] = 0
                return
            M = self.sig() if modo == 'IMM8' else self.lee(self.ea(modo))
            if o == 'LDA':
                setattr(self, acc, M)
                self.nz8(M)
                f['V'] = 0
                return
            if o in ('ADD', 'ADC'):
                c = f['C'] if o == 'ADC' else 0
                r, fl = upa(UOP['ADD'], av, M, c)
                f['H'] = fl['H']
            elif o in ('SUB', 'SBC', 'CMP'):
                c = f['C'] if o == 'SBC' else 0
                t = av - M - c
                r = t & 0xFF
                fl = dict(C=int(t < 0), V=int(((av ^ M) & (av ^ r) & 0x80) != 0))
            else:
                r = {'AND': av & M, 'BIT': av & M, 'EOR': av ^ M, 'ORA': av | M}[o]
                fl = dict(V=0, C=f['C'])
            self.nz8(r)
            f['V'] = fl['V']
            f['C'] = fl['C']
            if o not in ('CMP', 'BIT'):
                setattr(self, acc, r)
            return
        if cl == 'MEM16':
            r = e['reg']
            if e['oper'] == 'LD':
                v = self.sig16() if modo == 'IMM16' else self.lee16(self.ea(modo))
                self.set_r(r, v)
            else:
                d = self.ea(modo)
                v = self.get_r(r)
                self.esc(d, v >> 8)
                self.esc(d + 1, v & 0xFF)
            self.nz16(self.get_r(r))
            return
        if cl == 'ARIT16':
            r = e['reg']
            M = self.sig16() if modo == 'IMM16' else self.lee16(self.ea(modo))
            v = self.get_r(r)
            if e['oper'] == 'ADD':
                t = v + M
                res = t & 0xFFFF
                f['C'] = t >> 16
                f['V'] = int(((v ^ res) & (M ^ res) & 0x8000) != 0)
            else:
                t = v - M
                res = t & 0xFFFF
                f['C'] = int(t < 0)
                f['V'] = int(((v ^ M) & (v ^ res) & 0x8000) != 0)
            f['N'] = res >> 15
            f['Z'] = int(res == 0)
            if e['oper'] != 'CMP':
                self.set_r(r, res)
            return
        if cl == 'RMW':
            o, dst = e['oper'], e['dest']
            if dst == 'M':
                d = self.ea(modo)
                v = self.lee(d)
            else:
                v = getattr(self, dst)
            c0 = f['C']
            if o == 'CLR':
                r = 0
                f.update(N=0, Z=1, V=0, C=0)
            elif o == 'NEG':
                r = (-v) & 0xFF
                f['C'] = int(r != 0)
                f['V'] = int(r == 0x80)
            elif o == 'COM':
                r = (~v) & 0xFF
                f['C'] = 1
                f['V'] = 0
            elif o == 'INC':
                r = (v + 1) & 0xFF
                f['V'] = int(v == 0x7F)
            elif o == 'DEC':
                r = (v - 1) & 0xFF
                f['V'] = int(v == 0x80)
            elif o == 'TST':
                r = v
                f['V'] = 0
                f['C'] = 0
            else:
                if o == 'ASL':
                    c, r = v >> 7, (v << 1) & 0xFF
                elif o == 'ROL':
                    c, r = v >> 7, ((v << 1) | c0) & 0xFF
                elif o == 'LSR':
                    c, r = v & 1, v >> 1
                elif o == 'ROR':
                    c, r = v & 1, (c0 << 7) | (v >> 1)
                else:
                    c, r = v & 1, (v & 0x80) | (v >> 1)
                f['C'] = c
                f['V'] = (r >> 7) ^ c
            if o != 'CLR':
                self.nz8(r)
            if o != 'TST':
                if dst == 'M':
                    self.esc(d, r)
                else:
                    setattr(self, dst, r)
            return
        if cl == 'BRANCH':
            off = self.sig()
            off = off - 256 if off & 0x80 else off
            C, V, Z, N = f['C'], f['V'], f['Z'], f['N']
            cond = {'BRA': 1, 'BRN': 0, 'BHI': not (C | Z), 'BLS': C | Z, 'BCC': not C,
                    'BCS': C, 'BNE': not Z, 'BEQ': Z, 'BVC': not V, 'BVS': V,
                    'BPL': not N, 'BMI': N, 'BGE': not (N ^ V), 'BLT': N ^ V,
                    'BGT': not (Z | (N ^ V)), 'BLE': Z | (N ^ V)}[mn]
            if cond:
                self.PC = (self.PC + off) & 0xFFFF
            return
        if cl == 'BSR':
            off = self.sig()
            off = off - 256 if off & 0x80 else off
            self.push(self.PC & 0xFF)
            self.push(self.PC >> 8)
            self.PC = (self.PC + off) & 0xFFFF
            return
        if cl == 'JMP':
            self.PC = self.ea(modo)
            return
        if cl == 'JSR':
            d = self.ea(modo)
            self.push(self.PC & 0xFF)
            self.push(self.PC >> 8)
            self.PC = d
            return
        # MISC
        if mn == 'NOP':
            pass
        elif mn == 'TAP':
            v = self.A
            x = f['X']
            for i, k in enumerate(FL):
                f[k] = (v >> i) & 1
            f['X'] &= x
        elif mn == 'TPA':
            self.A = ccr_byte(f)
        elif mn in ('INX', 'DEX', 'INY', 'DEY'):
            r = mn[2]
            v = (getattr(self, r) + (1 if mn[0] == 'I' else -1)) & 0xFFFF
            setattr(self, r, v)
            f['Z'] = int(v == 0)
        elif mn in ('CLV', 'SEV', 'CLC', 'SEC', 'CLI', 'SEI'):
            f[mn[2]] = int(mn[0] == 'S')
        elif mn in ('SBA', 'CBA'):
            t = self.A - self.B
            r = t & 0xFF
            f['C'] = int(t < 0)
            f['V'] = int(((self.A ^ self.B) & (self.A ^ r) & 0x80) != 0)
            self.nz8(r)
            if mn == 'SBA':
                self.A = r
        elif mn == 'ABA':
            r, fl = upa(UOP['ADD'], self.A, self.B, 0)
            f.update(H=fl['H'], V=fl['V'], C=fl['C'])
            self.nz8(r)
            self.A = r
        elif mn in ('TAB', 'TBA'):
            v = self.A if mn == 'TAB' else self.B
            setattr(self, 'B' if mn == 'TAB' else 'A', v)
            self.nz8(v)
            f['V'] = 0
        elif mn in ('TSX', 'TSY'):
            setattr(self, mn[2], (self.SP + 1) & 0xFFFF)
        elif mn in ('TXS', 'TYS'):
            self.SP = (getattr(self, mn[1]) - 1) & 0xFFFF
        elif mn == 'INS':
            self.SP = (self.SP + 1) & 0xFFFF
        elif mn == 'DES':
            self.SP = (self.SP - 1) & 0xFFFF
        elif mn in ('PSHA', 'PSHB'):
            self.push(getattr(self, mn[3]))
        elif mn in ('PULA', 'PULB'):
            setattr(self, mn[3], self.pull())
        elif mn in ('PSHX', 'PSHY'):
            v = getattr(self, mn[3])
            self.push(v & 0xFF)
            self.push(v >> 8)
        elif mn in ('PULX', 'PULY'):
            h = self.pull()
            setattr(self, mn[3], (h << 8) | self.pull())
        elif mn == 'RTS':
            h = self.pull()
            self.PC = (h << 8) | self.pull()
        elif mn in ('ABX', 'ABY'):
            setattr(self, mn[2], (getattr(self, mn[2]) + self.B) & 0xFFFF)
        elif mn in ('XGDX', 'XGDY'):
            r = mn[3]
            d = (self.A << 8) | self.B
            self.set_r('D', getattr(self, r))
            setattr(self, r, d)
        elif mn == 'RTI':
            c = self.pull()
            x = f['X']
            for i, k in enumerate(FL):
                f[k] = (c >> i) & 1
            f['X'] &= x
            self.B = self.pull()
            self.A = self.pull()
            self.X = (self.pull() << 8) | self.pull()
            self.Y = (self.pull() << 8) | self.pull()
            self.PC = (self.pull() << 8) | self.pull()
        elif mn == 'MUL':
            d = self.A * self.B
            self.A, self.B = d >> 8, d & 0xFF
            f['C'] = self.B >> 7
        elif mn == 'SWI':
            self.trampa(0xFFF6)
        elif mn == 'IDIV':
            d = (self.A << 8) | self.B
            if self.X == 0:
                self.X = 0xFFFF
                f.update(Z=0, V=0, C=1)
            else:
                q, rr = divmod(d, self.X)
                self.X = q
                self.set_r('D', rr)
                f.update(Z=int(q == 0), V=0, C=0)
        elif mn in ('LSRD', 'ASLD'):
            d = (self.A << 8) | self.B
            if mn == 'LSRD':
                f['C'] = d & 1
                d >>= 1
            else:
                f['C'] = d >> 15
                d = (d << 1) & 0xFFFF
            self.set_r('D', d)
            f['N'] = d >> 15
            f['Z'] = int(d == 0)
            f['V'] = f['N'] ^ f['C']
        else:
            raise RuntimeError('sin implementar en referencia: ' + mn)

    def estado(self):
        return dict(A=self.A, B=self.B, X=self.X, Y=self.Y, SP=self.SP, PC=self.PC,
                    CCR=ccr_byte(self.f))


# ====================================================================== pruebas
def carga(texto, tam=1024):
    mem, simb, _ = ensambla(texto)
    return imagen(mem, tam), simb


def lockstep(texto, n_instr, irq_en=None, tam=1024):
    """Ejecuta en ambos modelos comparando el estado al final de cada instrucción.
    irq_en: {numero_de_instruccion: 'IRQ'|'XIRQ'} peticiones a inyectar."""
    img, simb = carga(texto, tam)
    mu, mr = Memoria(img), Memoria(img)
    u, r = MicroCPU(mu), RefCPU(mr)
    while u.P != FETCH1:              # secuencia de reset
        u.paso()
    assert u.estado() ['PC'] == r.PC, 'vector de reset'
    atendidas = []
    for k in range(n_instr):
        if irq_en and k in irq_en:
            (u.irq if irq_en[k] == 'IRQ' else u.xirq)()
        pc = u.PC
        u.instruccion()
        r.paso()
        if u.visito_av:
            t = u.visito_av
            # la máscara debe estar libre en la referencia
            assert (r.f['X'] if t == 'XIRQ' else r.f['I']) == 0, 'interrupción con máscara'
            r.trampa(0xFFF4, True) if t == 'XIRQ' else r.trampa(0xFFF2)
            atendidas.append((k, t))
        eu, er = u.estado(), r.estado()
        if eu != er or mu.m != mr.m:
            dif = [i for i in range(tam) if mu.m[i] != mr.m[i]][:8]
            raise AssertionError('DIFERENCIA tras instr %d (PC=%04X):\n micro %s\n ref   %s\n mem %s'
                                 % (k, pc, fmt(eu), fmt(er),
                                    ['%03X:%02X/%02X' % (i, mu.m[i], mr.m[i]) for i in dif]))
    return u, r, simb, atendidas


def fmt(e):
    return ' '.join('%s=%0*X' % (k, 4 if k in ('X', 'Y', 'SP', 'PC') else 2, v)
                    for k, v in e.items())
