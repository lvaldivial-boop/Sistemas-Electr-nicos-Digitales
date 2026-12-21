#!/usr/bin/env python3
"""
SAP-3 (Malvino & Brown, cap. 12) - modelo de referencia.

  * Tabla de instrucciones indexada por codigo de operacion (8085, apendice 6).
    No se incluyen DAA, DI, EI, RIM, SIM ni RST 0-7 (BCD e interrupciones, fuera
    del capitulo 12); esos codigos se ejecutan como NOP de 4 estados.
  * CPU estado T por estado T, con las mismas clases y los mismos estados que
    sap3_cpu.vhd.
  * Ensamblador y desensamblador iguales a los de sap3_monitor.vhd.
  * Genera src/sap3_pkg.vhd con la tabla.

Uso:  python3 sap3ref.py          (pruebas)
      python3 sap3ref.py --vhdl   (pruebas y genera sap3_pkg.vhd)
"""
import sys, os

R8 = ['B', 'C', 'D', 'E', 'H', 'L', 'M', 'A']
RP = ['B', 'D', 'H', 'SP']
RPP = ['B', 'D', 'H', 'PSW']
CC = ['NZ', 'Z', 'NC', 'C', 'PO', 'PE', 'P', 'M']
ALU = ['ADD', 'ADC', 'SUB', 'SBB', 'ANA', 'XRA', 'ORA', 'CMP']
ALUI = ['ADI', 'ACI', 'SUI', 'SBI', 'ANI', 'XRI', 'ORI', 'CPI']

# clases (mismos numeros que en VHDL)
K = dict(REG=0, X6=1, DAD=2, RDM=3, WRM=4, LDAX=5, STAX=6, INRM=7, IMM=8, MVIM=9,
         LXI=10, JMP=11, LDA=12, STA=13, LHLD=14, SHLD=15, CALL=16, RET=17, RCC=18,
         PUSH=19, POP=20, XTHL=21, IO=22, HLT=23)
KN = {v: k for k, v in K.items()}


def build_table():
    """T[op] = (nombre, op1, op2, imm, clase, estados, estados_sin_salto) o None"""
    T = [None] * 256

    def put(op, name, op1='', op2='', imm=0, k='REG', st=4, nt=None):
        assert T[op] is None, hex(op)
        T[op] = (name, op1, op2, imm, K[k], st, st if nt is None else nt)

    for d in range(8):
        for s in range(8):
            op = 0x40 | d << 3 | s
            if op == 0x76:
                put(op, 'HLT', k='HLT', st=5)
            elif s == 6:
                put(op, 'MOV', R8[d], 'M', k='RDM', st=7)
            elif d == 6:
                put(op, 'MOV', 'M', R8[s], k='WRM', st=7)
            else:
                put(op, 'MOV', R8[d], R8[s])
    for d in range(8):
        if d == 6:
            put(0x36, 'MVI', 'M', imm=1, k='MVIM', st=10)
            put(0x34, 'INR', 'M', k='INRM', st=10)
            put(0x35, 'DCR', 'M', k='INRM', st=10)
        else:
            put(0x06 | d << 3, 'MVI', R8[d], imm=1, k='IMM', st=7)
            put(0x04 | d << 3, 'INR', R8[d])
            put(0x05 | d << 3, 'DCR', R8[d])
    for f in range(8):
        for s in range(8):
            if s == 6:
                put(0x80 | f << 3 | 6, ALU[f], 'M', k='RDM', st=7)
            else:
                put(0x80 | f << 3 | s, ALU[f], R8[s])
        put(0xC6 | f << 3, ALUI[f], imm=1, k='IMM', st=7)
    for p in range(4):
        put(0x01 | p << 4, 'LXI', RP[p], imm=2, k='LXI', st=10)
        put(0x09 | p << 4, 'DAD', RP[p], k='DAD', st=10)
        put(0x03 | p << 4, 'INX', RP[p], k='X6', st=6)
        put(0x0B | p << 4, 'DCX', RP[p], k='X6', st=6)
        put(0xC5 | p << 4, 'PUSH', RPP[p], k='PUSH', st=12)
        put(0xC1 | p << 4, 'POP', RPP[p], k='POP', st=10)
    put(0x02, 'STAX', 'B', k='STAX', st=7)
    put(0x12, 'STAX', 'D', k='STAX', st=7)
    put(0x0A, 'LDAX', 'B', k='LDAX', st=7)
    put(0x1A, 'LDAX', 'D', k='LDAX', st=7)
    put(0x22, 'SHLD', imm=2, k='SHLD', st=16)
    put(0x2A, 'LHLD', imm=2, k='LHLD', st=16)
    put(0x32, 'STA', imm=2, k='STA', st=13)
    put(0x3A, 'LDA', imm=2, k='LDA', st=13)
    for op, n in [(0x07, 'RLC'), (0x0F, 'RRC'), (0x17, 'RAL'), (0x1F, 'RAR'),
                  (0x2F, 'CMA'), (0x37, 'STC'), (0x3F, 'CMC'), (0x00, 'NOP'), (0xEB, 'XCHG')]:
        put(op, n)
    put(0xC3, 'JMP', imm=2, k='JMP', st=10)
    put(0xCD, 'CALL', imm=2, k='CALL', st=18)
    put(0xC9, 'RET', k='RET', st=10)
    for c in range(8):
        put(0xC2 | c << 3, 'J' + CC[c], imm=2, k='JMP', st=10, nt=7)
        put(0xC4 | c << 3, 'C' + CC[c], imm=2, k='CALL', st=18, nt=9)
        put(0xC0 | c << 3, 'R' + CC[c], k='RCC', st=12, nt=6)
    put(0xE3, 'XTHL', k='XTHL', st=16)
    put(0xE9, 'PCHL', k='X6', st=6)
    put(0xF9, 'SPHL', k='X6', st=6)
    put(0xDB, 'IN', imm=1, k='IO', st=10)
    put(0xD3, 'OUT', imm=1, k='IO', st=10)
    return T


TABLE = build_table()

# Estados T copiados del apendice 6 del libro (comprobacion independiente de la tabla)
APP6 = {
    'ACI': 7, 'ADC r': 4, 'ADC M': 7, 'ADD r': 4, 'ADD M': 7, 'ADI': 7, 'ANA r': 4, 'ANA M': 7,
    'ANI': 7, 'CALL': 18, 'Ccc': (18, 9), 'CMA': 4, 'CMC': 4, 'CMP r': 4, 'CMP M': 7, 'CPI': 7,
    'DAD': 10, 'DCR r': 4, 'DCR M': 10, 'DCX': 6, 'HLT': 5, 'IN': 10, 'INR r': 4, 'INR M': 10,
    'INX': 6, 'Jcc': (10, 7), 'JMP': 10, 'LDA': 13, 'LDAX': 7, 'LHLD': 16, 'LXI': 10,
    'MOV r,r': 4, 'MOV r,M': 7, 'MOV M,r': 7, 'MVI r': 7, 'MVI M': 10, 'NOP': 4, 'ORA r': 4,
    'ORA M': 7, 'ORI': 7, 'OUT': 10, 'PCHL': 6, 'POP': 10, 'PUSH': 12, 'RAL': 4, 'RAR': 4,
    'Rcc': (12, 6), 'RET': 10, 'RLC': 4, 'RRC': 4, 'SBB r': 4, 'SBB M': 7, 'SBI': 7, 'SHLD': 16,
    'SPHL': 6, 'STA': 13, 'STAX': 7, 'STC': 4, 'SUB r': 4, 'SUB M': 7, 'SUI': 7, 'XCHG': 4,
    'XRA r': 4, 'XRA M': 7, 'XRI': 7, 'XTHL': 16,
}


def app6_key(e):
    n, o1, o2 = e[0], e[1], e[2]
    if n == 'MOV':
        return 'MOV r,M' if o2 == 'M' else ('MOV M,r' if o1 == 'M' else 'MOV r,r')
    if n == 'MVI':
        return 'MVI M' if o1 == 'M' else 'MVI r'
    if n in ALU or n in ('INR', 'DCR'):
        return n + (' M' if o1 == 'M' else ' r')
    if n in ('JMP', 'CALL', 'RET'):
        return n
    if n[0] == 'J':
        return 'Jcc'
    if n[0] == 'C' and n[1:] in CC:
        return 'Ccc'
    if n[0] == 'R' and n[1:] in CC:
        return 'Rcc'
    return n


def parity(v):
    return int(bin(v & 0xFF).count('1') % 2 == 0)


class CPU:
    def __init__(self, mem, start=0x0800, sw=0):
        self.m = mem; self.sw = sw
        self.out3 = []; self.out4 = []
        self.inq = []              # teclas para IN 02
        self.in_wait = 0           # lecturas seguidas de IN 02 sin tecla
        self.reset(start)

    def reset(self, start):
        self.pc = start; self.mar = 0; self.mdr = 0; self.ir = 0; self.t = 1
        self.r = [0] * 8           # B C D E H L (6 sin uso) A
        self.sp = 0x0000
        self.s = self.z = self.p = self.cy = 0
        self.lo = self.hi = 0; self.take = 1; self.halt = False

    # ------------------------------------------------------------ auxiliares
    def pair(self, p):
        r = self.r
        if p == 3: return self.sp
        return r[2 * p] << 8 | r[2 * p + 1]

    def setpair(self, p, v):
        v &= 0xFFFF
        if p == 3: self.sp = v
        else: self.r[2 * p] = v >> 8; self.r[2 * p + 1] = v & 0xFF

    @property
    def hl(self): return self.r[4] << 8 | self.r[5]

    def fbyte(self):
        return self.s << 7 | self.z << 6 | self.p << 2 | self.cy

    def szp(self, v):
        v &= 0xFF; self.s = v >> 7; self.z = int(v == 0); self.p = parity(v); return v

    def cond(self, c):
        return [not self.z, self.z, not self.cy, self.cy, not self.p, self.p, not self.s, self.s][c]

    def alu(self, f, b):
        a = self.r[7]
        if f == 0: v = a + b; self.cy = v >> 8
        elif f == 1: v = a + b + self.cy; self.cy = v >> 8
        elif f in (2, 7): v = a - b; self.cy = int(v < 0)
        elif f == 3: v = a - b - self.cy; self.cy = int(v < 0)
        elif f == 4: v = a & b; self.cy = 0
        elif f == 5: v = a ^ b; self.cy = 0
        else: v = a | b; self.cy = 0
        v = self.szp(v)
        if f != 7: self.r[7] = v

    def reg_exec(self, op):
        """instrucciones de 4 estados (se ejecutan en T4)"""
        r = self.r; a = r[7]
        if 0x40 <= op <= 0x7F:
            r[(op >> 3) & 7] = r[op & 7]
        elif 0x80 <= op <= 0xBF:
            self.alu((op >> 3) & 7, r[op & 7])
        elif op & 0xC7 == 0x04:
            d = (op >> 3) & 7; r[d] = self.szp(r[d] + 1)
        elif op & 0xC7 == 0x05:
            d = (op >> 3) & 7; r[d] = self.szp(r[d] - 1)
        elif op == 0x07: self.cy = a >> 7; r[7] = (a << 1 | a >> 7) & 0xFF
        elif op == 0x0F: self.cy = a & 1; r[7] = (a >> 1 | (a & 1) << 7) & 0xFF
        elif op == 0x17: c = self.cy; self.cy = a >> 7; r[7] = (a << 1 | c) & 0xFF
        elif op == 0x1F: c = self.cy; self.cy = a & 1; r[7] = (a >> 1 | c << 7) & 0xFF
        elif op == 0x2F: r[7] = a ^ 0xFF
        elif op == 0x37: self.cy = 1
        elif op == 0x3F: self.cy ^= 1
        elif op == 0xEB: r[2], r[4] = r[4], r[2]; r[3], r[5] = r[5], r[3]
        # NOP y codigos no definidos: nada

    # ------------------------------------------------------------ un estado T
    def step(self):
        if self.halt: return
        t = self.t; m = self.m; fin = False
        if t == 1: self.mar = self.pc
        elif t == 2: self.pc = (self.pc + 1) & 0xFFFF
        elif t == 3: self.ir = m[self.mar]
        else:
            op = self.ir; e = TABLE[op]; k = e[4] if e else K['REG']
            r = self.r; p = (op >> 4) & 3; c = (op >> 3) & 7
            addr = self.hi << 8 | self.lo
            def rd(): return m[self.mar]
            def inc_pc(): self.pc = (self.pc + 1) & 0xFFFF
            if k == K['REG']:
                self.reg_exec(op); fin = True
            elif k == K['X6']:
                if t == 4:
                    if op == 0xE9: self.pc = self.hl
                    elif op == 0xF9: self.sp = self.hl
                    elif op & 0x0F == 0x03: self.setpair(p, self.pair(p) + 1)
                    else: self.setpair(p, self.pair(p) - 1)
                elif t == 6: fin = True
            elif k == K['DAD']:
                if t == 4:
                    v = self.hl + self.pair(p); self.cy = v >> 16; self.setpair(2, v)
                elif t == 10: fin = True
            elif k == K['RDM']:
                if t == 4: self.mar = self.hl
                elif t == 6: self.mdr = rd()
                elif t == 7:
                    if op < 0x80: r[c] = self.mdr
                    else: self.alu(c, self.mdr)
                    fin = True
            elif k == K['WRM']:
                if t == 4: self.mar = self.hl
                elif t == 5: self.mdr = r[op & 7]
                elif t == 6: m[self.mar] = self.mdr
                elif t == 7: fin = True
            elif k == K['LDAX']:
                if t == 4: self.mar = self.pair(p)
                elif t == 6: self.mdr = rd()
                elif t == 7: r[7] = self.mdr; fin = True
            elif k == K['STAX']:
                if t == 4: self.mar = self.pair(p)
                elif t == 5: self.mdr = r[7]
                elif t == 6: m[self.mar] = self.mdr
                elif t == 7: fin = True
            elif k == K['INRM']:
                if t == 4: self.mar = self.hl
                elif t == 6: self.mdr = rd()
                elif t == 7: self.mdr = self.szp(self.mdr + (1 if op == 0x34 else -1))
                elif t == 8: m[self.mar] = self.mdr
                elif t == 10: fin = True
            elif k in (K['IMM'], K['MVIM'], K['IO']):
                if t == 4: self.mar = self.pc
                elif t == 5: inc_pc()
                elif t == 6: self.mdr = rd()
                elif k == K['IMM'] and t == 7:
                    if op < 0x40: r[c] = self.mdr
                    else: self.alu(c, self.mdr)
                    fin = True
                elif k == K['MVIM']:
                    if t == 7: self.mar = self.hl
                    elif t == 8: m[self.mar] = self.mdr
                    elif t == 10: fin = True
                elif k == K['IO']:
                    if t == 8:
                        if op == 0xDB:
                            if self.mdr == 1: r[7] = self.sw
                            elif self.mdr == 2 and self.inq:
                                r[7] = self.inq.pop(0); self.in_wait = 0
                            else:
                                r[7] = 0
                                if self.mdr == 2: self.in_wait += 1
                        else:
                            if self.mdr == 3: self.out3.append(r[7])
                            if self.mdr == 4: self.out4.append(r[7])
                    elif t == 10: fin = True
            elif k == K['HLT']:
                if t == 5: self.halt = True; return
            elif k == K['RET']:
                if t == 4: self.mar = self.sp
                elif t == 6: self.lo = rd()
                elif t == 7: self.mar = (self.sp + 1) & 0xFFFF
                elif t == 9: self.hi = rd()
                elif t == 10:
                    self.pc = self.hi << 8 | self.lo; self.sp = (self.sp + 2) & 0xFFFF; fin = True
            elif k == K['RCC']:
                if t == 4: self.take = int(self.cond(c))
                elif not self.take:
                    if t == 6: fin = True
                elif t == 5: self.mar = self.sp
                elif t == 7: self.lo = rd()
                elif t == 8: self.mar = (self.sp + 1) & 0xFFFF
                elif t == 10: self.hi = rd()
                elif t == 11: self.pc = self.hi << 8 | self.lo; self.sp = (self.sp + 2) & 0xFFFF
                elif t == 12: fin = True
            elif k in (K['PUSH'], K['POP'], K['XTHL']):
                if k == K['PUSH']:
                    hi, lo = (r[7], self.fbyte()) if p == 3 else (r[2 * p], r[2 * p + 1])
                    if t == 4: self.mar = (self.sp - 1) & 0xFFFF
                    elif t == 5: self.mdr = hi
                    elif t == 6: m[self.mar] = self.mdr
                    elif t == 7: self.mar = (self.sp - 2) & 0xFFFF
                    elif t == 8: self.mdr = lo
                    elif t == 9: m[self.mar] = self.mdr
                    elif t == 10: self.sp = (self.sp - 2) & 0xFFFF
                    elif t == 12: fin = True
                else:
                    if t == 4: self.mar = self.sp
                    elif t == 6: self.lo = rd()
                    elif t == 7: self.mar = (self.sp + 1) & 0xFFFF
                    elif t == 9: self.hi = rd()
                    elif k == K['POP'] and t == 10:
                        if p == 3:
                            r[7] = self.hi; f = self.lo
                            self.s, self.z, self.p, self.cy = f >> 7 & 1, f >> 6 & 1, f >> 2 & 1, f & 1
                        else:
                            r[2 * p] = self.hi; r[2 * p + 1] = self.lo
                        self.sp = (self.sp + 2) & 0xFFFF; fin = True
                    elif k == K['XTHL']:
                        if t == 10: self.mar = self.sp
                        elif t == 11: self.mdr = r[5]
                        elif t == 12: m[self.mar] = self.mdr
                        elif t == 13: self.mar = (self.sp + 1) & 0xFFFF
                        elif t == 14: self.mdr = r[4]
                        elif t == 15: m[self.mar] = self.mdr
                        elif t == 16: r[5] = self.lo; r[4] = self.hi; fin = True
            else:
                # JMP/Jcc, LXI, LDA, STA, LHLD, SHLD, CALL/Ccc: leen 2 bytes en T4..T9
                if t == 4:
                    cnd = True
                    if k in (K['JMP'], K['CALL']) and op not in (0xC3, 0xCD):
                        cnd = self.cond(c)
                    self.take = int(cnd)
                    if cnd: self.mar = self.pc
                    else: inc_pc()
                elif not self.take:
                    if t == 5: inc_pc()
                    elif (k == K['JMP'] and t == 7) or (k == K['CALL'] and t == 9): fin = True
                elif t == 5: inc_pc()
                elif t == 6: self.lo = rd()
                elif t == 7: self.mar = self.pc
                elif t == 8: inc_pc()
                elif t == 9: self.hi = rd()
                elif k == K['JMP']:
                    self.pc = addr; fin = True                       # T10
                elif k == K['LXI']:
                    self.setpair(p, addr); fin = True                # T10
                elif k == K['LDA']:
                    if t == 10: self.mar = addr
                    elif t == 12: self.mdr = rd()
                    elif t == 13: r[7] = self.mdr; fin = True
                elif k == K['STA']:
                    if t == 10: self.mar = addr
                    elif t == 11: self.mdr = r[7]
                    elif t == 12: m[self.mar] = self.mdr
                    elif t == 13: fin = True
                elif k == K['LHLD']:
                    if t == 10: self.mar = addr
                    elif t == 12: r[5] = rd()
                    elif t == 13: self.mar = (addr + 1) & 0xFFFF
                    elif t == 15: r[4] = rd()
                    elif t == 16: fin = True
                elif k == K['SHLD']:
                    if t == 10: self.mar = addr
                    elif t == 11: self.mdr = r[5]
                    elif t == 12: m[self.mar] = self.mdr
                    elif t == 13: self.mar = (addr + 1) & 0xFFFF
                    elif t == 14: self.mdr = r[4]
                    elif t == 15: m[self.mar] = self.mdr
                    elif t == 16: fin = True
                else:                                                # CALL
                    if t == 10: self.mar = (self.sp - 1) & 0xFFFF
                    elif t == 11: self.mdr = self.pc >> 8
                    elif t == 12: m[self.mar] = self.mdr
                    elif t == 13: self.mar = (self.sp - 2) & 0xFFFF
                    elif t == 14: self.mdr = self.pc & 0xFF
                    elif t == 15: m[self.mar] = self.mdr
                    elif t == 16: self.sp = (self.sp - 2) & 0xFFFF; self.pc = addr
                    elif t == 18: fin = True
        self.t = 1 if fin else t + 1
        assert self.t <= 18


def run(mem, start=0x0800, sw=0, maxstates=2_000_000, cpu=None):
    c = cpu or CPU(mem, start, sw); n = 0
    while not c.halt and n < maxstates:
        c.step(); n += 1
    return c, n


# ---------------------------------------------------------------- ensamblador
def ishex(s): return len(s) > 0 and all(ch in '0123456789ABCDEF' for ch in s)


def tokenize(line):
    toks = []; cur = ''
    for ch in line.upper():
        if ch in ' ,:\t':
            if cur: toks.append(cur); cur = ''
        else:
            cur += ch
    if cur: toks.append(cur)
    return [t if len(t) <= 5 else t[:5] + '#' for t in toks]    # '#': demasiado largo


def match(mn, ops):
    """busqueda secuencial por codigo, como en sap3_monitor.vhd"""
    for op in range(256):
        e = TABLE[op]
        if e is None or e[0] != mn: continue
        need = [x for x in (e[1], e[2]) if x]
        if len(ops) != len(need) + (1 if e[3] else 0): continue
        if ops[:len(need)] != need: continue
        if e[3]:
            v = ops[-1]
            if not ishex(v) or len(v) > (2 if e[3] == 1 else 4): continue
            val = int(v, 16)
            return [op, val & 0xFF] + ([val >> 8] if e[3] == 2 else [])
        return [op]
    return None


def opstr(e, b1, b2):
    s = e[1]
    if e[2]: s += ',' + e[2]
    if e[3]:
        v = '%02X' % b1 if e[3] == 1 else '%02X%02X' % (b2, b1)
        s = s + ',' + v if s else v
    return s


def disasm(addr, mem):
    b0, b1, b2 = mem[addr], mem[(addr + 1) & 0xFFFF], mem[(addr + 2) & 0xFFFF]
    e = TABLE[b0]
    n = 1 + (e[3] if e else 0)
    bs = ' '.join('%02X' % x for x in [b0, b1, b2][:n])
    if e is None:
        return '%04X: %-8s  ???' % (addr, bs), 1
    return ('%04X: %-8s  %-4s %s' % (addr, bs, e[0], opstr(e, b1, b2))).rstrip(), n


def assemble_lines(lines, mem, cur=0x0800):
    out = []
    for line in lines:
        line = line.split(';')[0]
        tk = tokenize(line)
        if not tk: continue
        base = 0
        if len(tk[0]) == 4 and ishex(tk[0]):
            cur = int(tk[0], 16); base = 1
        if len(tk) == base: continue
        rest = tk[base:]
        if all(len(x) == 2 and ishex(x) for x in rest):
            bs = [int(x, 16) for x in rest]
        else:
            bs = match(rest[0], rest[1:])
            assert bs is not None, line
        for i, v in enumerate(bs): mem[(cur + i) & 0xFFFF] = v
        out.append(disasm(cur, mem)[0]); cur += len(bs)
    return out, cur


# ---------------------------------------------------------------- programas
PRE = [  # precargado: ejemplo 12-1 (700 + 900 = 1600 = 0640H en HL) con subrutina
    '0800 LXI SP,E000', 'MVI A,00', 'MVI B,02', 'MVI C,BC', 'MVI D,03', 'MVI E,84',
    'ADD C', 'ADD E', 'MOV L,A', 'MVI A,00', 'ADC B', 'ADC D', 'MOV H,A',
    'CALL 0820', 'HLT',
    '0820 MOV A,H', 'OUT 03', 'MOV A,L', 'OUT 03', 'RET']

MUL16 = [  # 200 x 150 = 30000 = 7530H con DAD
    '0800 LXI SP,E000', 'LXI H,0000', 'LXI D,00C8', 'MVI B,96',
    'DAD D', 'DCR B', 'JNZ 080B',
    'CALL 0820', 'HLT',
    '0820 MOV A,H', 'OUT 03', 'MOV A,L', 'OUT 03', 'RET']

COPY = [  # ejemplo 12-4: copia 2000H-20FFH a 3000H-30FFH
    '0800 LXI H,1FFF', 'INX H', 'MOV B,M', 'MOV A,H', 'ADI 10', 'MOV H,A', 'MOV M,B',
    'SUI 10', 'MOV H,A', 'MOV A,L', 'CPI FF', 'JNZ 0803', 'HLT']

MSG = [  # texto en PuTTY con apuntador, subrutina y pila
    '0800 LXI SP,E000', 'LXI H,0900', 'CALL 0820', 'HLT',
    '0820 PUSH PSW', 'MOV A,M', 'ORA A', 'JZ 082C', 'OUT 04', 'INX H', 'JMP 0821',
    'POP PSW', 'RET',
    '0900 53 41 50 2D 33 20 41', '4D 49 42 41 37 0D 0A', '00']

PUSHPOP = [  # ejemplo de la Fig. 12-10 con AF=1245 (F=45: Z=1 P=1 CY=1), DE=5678, HL=9A25
    '0800 LXI SP,2100', 'LXI H,1245', 'PUSH H', 'POP PSW',
    'LXI D,5678', 'LXI H,9A25', 'PUSH PSW', 'PUSH D', 'PUSH H', 'POP B', 'HLT']


def fresh(lines, sw=0):
    mem = [0] * 65536
    lst, _ = assemble_lines(lines, mem)
    c, n = run(mem, sw=sw)
    return c, n, mem, lst


def single(op_bytes, setup, stop_after=1):
    """ejecuta una instruccion con un estado inicial y regresa la CPU"""
    mem = [0] * 65536
    for i, v in enumerate(op_bytes): mem[0x0800 + i] = v
    c = CPU(mem); setup(c, mem)
    n = 0
    while True:
        c.step(); n += 1
        if c.t == 1 or c.halt: break
    return c, n, mem


def tests():
    # ---- tabla contra el apendice 6
    nins = 0
    for op, e in enumerate(TABLE):
        if e is None: continue
        nins += 1
        want = APP6[app6_key(e)]
        want = want if isinstance(want, tuple) else (want, want)
        assert (e[5], e[6]) == want, (hex(op), e, want)
    # ---- estados T medidos en el modelo
    for op, e in enumerate(TABLE):
        bs = [op, 0x00, 0x09]
        for cnd in (True, False):
            def setup(c, mem, cnd=cnd):
                c.sp = 0x2100; mem[0x2100] = 0x00; mem[0x2101] = 0x09
                cc = (op >> 3) & 7
                # pone las banderas para que la condicion se cumpla (o no)
                val = [0, 1, 0, 1, 0, 1, 0, 1][cc]
                if not cnd: val ^= 1
                c.z = c.cy = c.p = c.s = 0
                if cc in (0, 1): c.z = val
                elif cc in (2, 3): c.cy = val
                elif cc in (4, 5): c.p = val
                else: c.s = val
            c, n, _ = single(bs, setup)
            st = 4 if e is None else (e[5] if cnd else e[6])
            assert n == st, (hex(op), e, cnd, n, st)
    print('estados T: OK (%d instrucciones contra el apendice 6)' % nins)

    # ---- ejemplos de banderas del capitulo 12
    def chk(ops, init, want):
        def setup(c, mem):
            for k, v in init.items():
                if k in R8: c.r[R8.index(k)] = v
                elif k == 'BC': c.setpair(0, v)
                elif k == 'DE': c.setpair(1, v)
                elif k == 'HL': c.setpair(2, v)
                else: setattr(c, k, v)
        c, _, mem = single(ops, setup)
        for k, v in want.items():
            got = c.r[R8.index(k)] if k in R8 else {'BC': c.pair(0), 'DE': c.pair(1),
                                                     'HL': c.pair(2)}.get(k, None)
            if got is None: got = getattr(c, k)
            assert got == v, (ops, k, got, v)
    chk([0x83], dict(A=0xF1, E=0x08), dict(A=0xF9, cy=0))            # ADD E
    chk([0x85], dict(A=0xFF, L=0x01), dict(A=0x00, cy=1))            # ADD L
    chk([0x8B], dict(A=0x83, E=0x12, cy=1), dict(A=0x96, cy=0))      # ADC E
    chk([0x91], dict(A=0x0F, C=0x01), dict(A=0x0E, cy=0))            # SUB C
    chk([0x91], dict(A=0x0C, C=0x12), dict(A=0xFA, cy=1))            # SUB C con prestamo
    chk([0x9B], dict(A=0xFF, E=0x02, cy=1), dict(A=0xFC, cy=0))      # SBB E
    chk([0x04], dict(B=0xFF, s=1, z=0, cy=0), dict(B=0, s=0, z=1, cy=0))   # INR B
    chk([0x1D], dict(E=0x00, z=1), dict(E=0xFF, s=1, z=0, cy=0))     # DCR E
    chk([0x17], dict(A=0x74, cy=1), dict(A=0xE9, cy=0))              # RAL
    chk([0x1F], dict(A=0x74, cy=1), dict(A=0xBA, cy=0))              # RAR
    chk([0x07], dict(A=0x74, cy=1), dict(A=0xE8, cy=0))              # RLC
    chk([0x0F], dict(A=0x74, cy=1), dict(A=0x3A, cy=0))              # RRC
    chk([0x17], dict(A=0x07, cy=0), dict(A=0x0E))                    # RAL x2
    chk([0x1F], dict(A=0x18, cy=0), dict(A=0x0C))                    # RAR /2
    chk([0xBA], dict(A=0xF8, D=0xF8, z=0), dict(A=0xF8, z=1))        # CMP D
    chk([0x09], dict(BC=0xF521, HL=0x0003), dict(HL=0xF524))         # DAD B
    chk([0x19], dict(DE=0x0001, HL=0xFFFF), dict(HL=0x0000, cy=1))   # DAD D
    chk([0x29], dict(HL=0x1234), dict(HL=0x2468))                    # DAD H
    chk([0x03], dict(BC=0xFFFF, s=1, p=1), dict(BC=0, s=1, z=0, p=1, cy=0))  # INX B
    chk([0x37], dict(cy=0), dict(cy=1)); chk([0x3F], dict(cy=1), dict(cy=0))
    chk([0xEB], dict(DE=0x1234, HL=0xABCD), dict(DE=0xABCD, HL=0x1234))      # XCHG
    print('ejemplos de banderas del capitulo 12: OK')

    # ---- ejemplo 12-1 (precargado)
    c, n, mem, lst = fresh(PRE)
    assert c.pair(2) == 0x0640 and c.out3 == [0x06, 0x40], (hex(c.pair(2)), c.out3)
    assert mem[0xDFFE] == 0x18 and mem[0xDFFF] == 0x08 and c.sp == 0xE000
    print('\n'.join(lst)); print('precargado 700+900 -> HL=%04X OUT3=%s estados %d\n' %
                                 (c.pair(2), [hex(x) for x in c.out3], n))
    PRE_BYTES = [mem[0x0800 + i] for i in range(0x18)] + [mem[0x0820 + i] for i in range(6)]
    # ---- ejemplo 12-2: 900 - 700 = 200 = 00C8H
    c, n, _, _ = fresh(['0800 MVI A,84', 'SUI BC', 'MOV L,A', 'MVI A,03', 'SBI 02', 'MOV H,A', 'HLT'])
    assert c.pair(2) == 0x00C8, hex(c.pair(2))
    # ---- ejemplo 12-3: contador hasta FFH
    c, n, _, _ = fresh(['0800 MVI E,00', 'INR E', 'MOV A,E', 'CPI FF', 'JNZ 0802', 'HLT'])
    assert c.r[7] == 0xFF and c.z == 1
    # ---- ejemplo de JC/JNC
    c, n, _, _ = fresh(['0800 MVI A,FE', 'ADI 01', 'JNC 0802', 'MVI A,C4', 'JC 0810',
                        '0810 MOV L,A', 'HLT'])
    assert c.r[5] == 0xC4
    print('ejemplos 12-2 (HL=00C8), 12-3 (A=FF) y JC/JNC (L=C4): OK')
    # ---- ejemplo 12-4: copia de bloque
    mem = [0] * 65536
    for i in range(256): mem[0x2000 + i] = (i * 7 + 3) & 0xFF
    assemble_lines(COPY, mem)
    c, n = run(mem)
    assert all(mem[0x3000 + i] == mem[0x2000 + i] for i in range(256)) and c.hl == 0x20FF
    print('ejemplo 12-4 copia 2000-20FF a 3000-30FF: OK, estados', n)
    # ---- PUSH/POP de las figuras 12-10
    c, n, mem, lst = fresh(PUSHPOP)
    assert [mem[a] for a in range(0x20FA, 0x2100)] == [0x25, 0x9A, 0x78, 0x56, 0x45, 0x12]
    assert c.r[7] == 0x12 and (c.s, c.z, c.p, c.cy) == (0, 1, 1, 1)
    assert c.pair(0) == 0x9A25 and c.sp == 0x20FC
    print('PUSH/POP de la Fig. 12-10: OK (pila 20FA..20FF = 25 9A 78 56 45 12)')
    # ---- multiplicacion 16 bits
    c, n, mem, lst = fresh(MUL16)
    assert c.out3 == [0x75, 0x30], c.out3
    print('\n'.join(lst)); print('200 x 150 -> OUT3 =', [hex(x) for x in c.out3], 'estados', n, '\n')
    # ---- mensaje
    c, n, mem, lst = fresh(MSG)
    txt = bytes(c.out4).decode()
    assert txt == 'SAP-3 AMIBA7\r\n', repr(txt)
    print('\n'.join(lst)); print('mensaje ->', repr(txt), 'estados', n)
    # ---- IN 01
    c, n, _, _ = fresh(['0800 IN 01', 'CMA', 'OUT 03', 'HLT'], sw=0x5A)
    assert c.out3 == [0xA5]
    # ---- ensamblador: todos los codigos se pueden ensamblar y desensamblar
    for op, e in enumerate(TABLE):
        if e is None: continue
        mem = [0] * 65536; mem[0x0800:0x0803] = [op, 0x34, 0x12]
        txt, nb = disasm(0x0800, mem)
        mnem = txt[16:].split()
        line = ' '.join([mnem[0]] + (mnem[1].split(',') if len(mnem) > 1 else []))
        bs = match(tokenize(line)[0], tokenize(line)[1:])
        assert bs == [op, 0x34, 0x12][:nb], (hex(op), line, bs)
    assert assemble_lines(['0800 CC 0900'], [0] * 65536)[0][0].startswith('0800: DC 00 09')
    print('ensamblador/desensamblador: los %d codigos ida y vuelta OK' % nins)
    print('todo OK')
    return PRE_BYTES


# ---------------------------------------------------------------- VHDL
def gen_vhdl(path):
    def s4(x): return '"%-4s"' % x
    def s3(x): return '"%-3s"' % x
    rows = []
    for op in range(256):
        e = TABLE[op]
        if e is None:
            rows.append('        16#%02X# => (v => \'0\', name => "??? ", o1 => "   ", o2 => \' \', imm => 0, k => 0, st => 4, nt => 4)' % op)
        else:
            rows.append('        16#%02X# => (v => \'1\', name => %s, o1 => %s, o2 => \'%s\', imm => %d, k => %2d, st => %2d, nt => %2d)'
                        % (op, s4(e[0]), s3(e[1]), e[2] or ' ', e[3], e[4], e[5], e[6]))
    kconst = '\n'.join('    constant K_%-5s : natural := %2d;' % (n, v) for n, v in sorted(K.items(), key=lambda x: x[1]))
    txt = f'''-- ============================================================================
-- SAP-3 (Malvino & Brown, cap. 12) - paquete con la tabla de instrucciones
--   Tabla indexada por codigo de operacion (8085, apendice 6 del libro).
--   No incluye DAA, DI, EI, RIM, SIM ni RST (BCD e interrupciones); esos
--   codigos y los no definidos se ejecutan como NOP de 4 estados.
--   La usan la CPU (clase), el ensamblador, el desensamblador y el LCD.
--   ARCHIVO GENERADO por tools/sap3ref.py --vhdl  (no editar a mano)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

package sap3_pkg is
{kconst}

    type ins_t is record
        v    : std_logic;               -- '1' instruccion valida
        name : string(1 to 4);          -- mnemonico
        o1   : string(1 to 3);          -- primer operando fijo (A..L, M, SP, PSW)
        o2   : character;               -- segundo operando fijo (MOV)
        imm  : natural range 0 to 2;    -- 0 sin dato, 1 byte, 2 direccion o dble
        k    : natural range 0 to 23;   -- clase de ejecucion
        st   : natural range 0 to 18;   -- estados T (con salto)
        nt   : natural range 0 to 18;   -- estados T (sin salto)
    end record;

    type table_t is array (0 to 255) of ins_t;

    constant TABLE : table_t := (
{(','+chr(10)).join(rows)}
    );

    function ins_of (op : byte_t) return ins_t;
end package;

package body sap3_pkg is
    function ins_of (op : byte_t) return ins_t is
    begin
        return TABLE(to_integer(unsigned(op)));
    end function;
end package body;
'''
    open(path, 'w').write(txt)
    print('generado', path)


if __name__ == '__main__':
    pre = tests()
    if '--vhdl' in sys.argv:
        here = os.path.dirname(os.path.abspath(__file__))
        gen_vhdl(os.path.join(here, '..', 'src', 'sap3_pkg.vhd'))
        print('PRE =', ' '.join('%02X' % b for b in pre))
