#!/usr/bin/env python3
"""
Copia linea por linea del proceso de src/sap3_cpu.vhd en Python, con la misma
estructura if/elsif y la misma diferencia entre senales (valor anterior) y
variables (valor nuevo). Se compara contra el modelo sap3ref.py en todas las
instrucciones y en los programas de ejemplo. Sirve para encontrar errores de
control (ramas que se ejecutan en el estado equivocado) sin un simulador VHDL.
"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sap3ref as R
from sap3ref import K, TABLE


def parity(v):
    return 0 if bin(v & 0xFF).count('1') % 2 else 1


class VCPU:
    def __init__(self, mem, start=0x0800, sw=0):
        self.mem = mem; self.sw = sw; self.out3 = []; self.out4 = []; self.inq = []
        # senales
        self.rg = [0] * 8; self.pc = start; self.mar = start; self.sp = 0
        self.mdr = 0; self.ir = 0; self.lo = 0; self.hi = 0
        self.fs = self.fz = self.fp = self.fcy = 0
        self.t = 1; self.halt = 0; self.take = 1; self.we = 0
        self.halted_states = 0

    def step(self):
        if self.halt: return
        mem_q = self.mem[self.mar]                # BRAM: dato de la direccion actual
        r = list(self.rg); V = dict(pc=self.pc, sp=self.sp, mar=self.mar, mdr=self.mdr, ir=self.ir,
                                    lo=self.lo, hi=self.hi, s=self.fs, z=self.fz, p=self.fp,
                                    cy=self.fcy, take=self.take, halt=0, t=self.t, we=0)
        fin = False
        ir = self.ir; mdr = self.mdr; hi = self.hi; lo = self.lo; take = self.take
        fs, fz, fp, fcy = self.fs, self.fz, self.fp, self.fcy
        e = TABLE[ir]; k = e[4] if e else 0
        pp = (ir >> 4) & 3; cc = (ir >> 3) & 7; ss = ir & 7
        addr = hi << 8 | lo

        def set_szp(v):
            V['s'] = v >> 7 & 1; V['z'] = int(v == 0); V['p'] = parity(v)

        def get_pair(n):
            if n == 0: return r[0] << 8 | r[1]
            if n == 1: return r[2] << 8 | r[3]
            if n == 2: return r[4] << 8 | r[5]
            return V['sp']

        def set_pair(n, v):
            v &= 0xFFFF
            if n == 3: V['sp'] = v
            else: r[2 * n] = v >> 8; r[2 * n + 1] = v & 0xFF

        def alu(f, bv):
            av = r[7]; ci = V['cy']
            if f == 0: x9 = av + bv
            elif f == 1: x9 = av + bv + ci
            elif f in (2, 7): x9 = (av - bv) & 0x1FF
            elif f == 3: x9 = (av - bv - ci) & 0x1FF
            elif f == 4: x9 = av & bv
            elif f == 5: x9 = av ^ bv
            else: x9 = av | bv
            V['cy'] = x9 >> 8 & 1 if f < 4 or f == 7 else 0
            res = x9 & 0xFF; set_szp(res)
            if f != 7: r[7] = res

        def reg_exec(op):
            d = op >> 3 & 7; s = op & 7; a = r[7]; c0 = V['cy']
            if op >> 6 == 1: r[d] = r[s]
            elif op >> 6 == 2: alu(d, r[s])
            elif op >> 6 == 0 and op & 7 == 4:
                res = (r[d] + 1) & 0xFF; set_szp(res); r[d] = res
            elif op >> 6 == 0 and op & 7 == 5:
                res = (r[d] - 1) & 0xFF; set_szp(res); r[d] = res
            else:
                if op == 0x07: V['cy'] = a >> 7; r[7] = (a << 1 | a >> 7) & 0xFF
                elif op == 0x0F: V['cy'] = a & 1; r[7] = (a >> 1 | (a & 1) << 7)
                elif op == 0x17: V['cy'] = a >> 7; r[7] = (a << 1 | c0) & 0xFF
                elif op == 0x1F: V['cy'] = a & 1; r[7] = (c0 << 7 | a >> 1)
                elif op == 0x2F: r[7] = a ^ 0xFF
                elif op == 0x37: V['cy'] = 1
                elif op == 0x3F: V['cy'] = 1 - V['cy']
                elif op == 0xEB:
                    r[2], r[4] = r[4], r[2]; r[3], r[5] = r[5], r[3]

        def cond(n):
            return [1 - fz, fz, 1 - fcy, fcy, 1 - fp, fp, 1 - fs, fs][n]

        vt = V['t']
        if vt == 1: V['mar'] = V['pc']
        elif vt == 2: V['pc'] = (V['pc'] + 1) & 0xFFFF
        elif vt == 3: V['ir'] = mem_q
        else:
            if k == K['REG']:
                reg_exec(ir); fin = True
            elif k == K['X6']:
                if vt == 4:
                    w = get_pair(2)
                    if ir == 0xE9: V['pc'] = w
                    elif ir == 0xF9: V['sp'] = w
                    else:
                        w = get_pair(pp)
                        if not ir & 8: set_pair(pp, w + 1)
                        else: set_pair(pp, w - 1)
                elif vt == 6: fin = True
            elif k == K['DAD']:
                if vt == 4:
                    x17 = get_pair(2) + get_pair(pp)
                    V['cy'] = x17 >> 16 & 1; set_pair(2, x17)
                elif vt == 10: fin = True
            elif k == K['RDM']:
                if vt == 4: V['mar'] = get_pair(2)
                elif vt == 6: V['mdr'] = mem_q
                elif vt == 7:
                    if not ir & 0x80: r[cc] = mdr
                    else: alu(cc, mdr)
                    fin = True
            elif k == K['WRM']:
                if vt == 4: V['mar'] = get_pair(2)
                elif vt == 5: V['mdr'] = r[ss]
                elif vt == 6: V['we'] = 1
                elif vt == 7: fin = True
            elif k == K['LDAX']:
                if vt == 4: V['mar'] = get_pair(pp)
                elif vt == 6: V['mdr'] = mem_q
                elif vt == 7: r[7] = mdr; fin = True
            elif k == K['STAX']:
                if vt == 4: V['mar'] = get_pair(pp)
                elif vt == 5: V['mdr'] = r[7]
                elif vt == 6: V['we'] = 1
                elif vt == 7: fin = True
            elif k == K['INRM']:
                if vt == 4: V['mar'] = get_pair(2)
                elif vt == 6: V['mdr'] = mem_q
                elif vt == 7:
                    res = (mdr + 1) & 0xFF if not ir & 1 else (mdr - 1) & 0xFF
                    set_szp(res); V['mdr'] = res
                elif vt == 8: V['we'] = 1
                elif vt == 10: fin = True
            elif k in (K['IMM'], K['MVIM'], K['IO']):
                if vt == 4: V['mar'] = V['pc']
                elif vt == 5: V['pc'] = (V['pc'] + 1) & 0xFFFF
                elif vt == 6: V['mdr'] = mem_q
                elif k == K['IMM']:
                    if not ir & 0x80: r[cc] = mdr
                    else: alu(cc, mdr)
                    fin = True
                elif k == K['MVIM']:
                    if vt == 7: V['mar'] = get_pair(2)
                    elif vt == 8: V['we'] = 1
                    elif vt == 10: fin = True
                else:
                    if vt == 8:
                        if ir == 0xDB:
                            if mdr == 1: r[7] = self.sw
                            elif mdr == 2 and self.inq: r[7] = self.inq.pop(0)
                            else: r[7] = 0
                        else:
                            if mdr == 3: self.out3.append(r[7])
                            if mdr == 4: self.out4.append(r[7])
                    elif vt == 10: fin = True
            elif k == K['HLT']:
                if vt == 5: V['halt'] = 1
            elif k == K['RET']:
                if vt == 4: V['mar'] = V['sp']
                elif vt == 6: V['lo'] = mem_q
                elif vt == 7: V['mar'] = (V['sp'] + 1) & 0xFFFF
                elif vt == 9: V['hi'] = mem_q
                elif vt == 10: V['pc'] = hi << 8 | lo; V['sp'] = (V['sp'] + 2) & 0xFFFF; fin = True
            elif k == K['RCC']:
                if vt == 4: V['take'] = cond(cc)
                elif take == 0:
                    if vt == 6: fin = True
                elif vt == 5: V['mar'] = V['sp']
                elif vt == 7: V['lo'] = mem_q
                elif vt == 8: V['mar'] = (V['sp'] + 1) & 0xFFFF
                elif vt == 10: V['hi'] = mem_q
                elif vt == 11: V['pc'] = hi << 8 | lo; V['sp'] = (V['sp'] + 2) & 0xFFFF
                elif vt == 12: fin = True
            elif k == K['PUSH']:
                if vt == 4: V['mar'] = (V['sp'] - 1) & 0xFFFF
                elif vt == 5: V['mdr'] = r[7] if pp == 3 else r[2 * pp]
                elif vt == 6: V['we'] = 1
                elif vt == 7: V['mar'] = (V['sp'] - 2) & 0xFFFF
                elif vt == 8: V['mdr'] = (fs << 7 | fz << 6 | fp << 2 | fcy) if pp == 3 else r[2 * pp + 1]
                elif vt == 9: V['we'] = 1
                elif vt == 10: V['sp'] = (V['sp'] - 2) & 0xFFFF
                elif vt == 12: fin = True
            elif k in (K['POP'], K['XTHL']):
                if vt == 4: V['mar'] = V['sp']
                elif vt == 6: V['lo'] = mem_q
                elif vt == 7: V['mar'] = (V['sp'] + 1) & 0xFFFF
                elif vt == 9: V['hi'] = mem_q
                elif k == K['POP']:
                    if vt == 10:
                        if pp == 3:
                            r[7] = hi; V['s'] = lo >> 7 & 1; V['z'] = lo >> 6 & 1
                            V['p'] = lo >> 2 & 1; V['cy'] = lo & 1
                        else:
                            r[2 * pp] = hi; r[2 * pp + 1] = lo
                        V['sp'] = (V['sp'] + 2) & 0xFFFF; fin = True
                else:
                    if vt == 10: V['mar'] = V['sp']
                    elif vt == 11: V['mdr'] = r[5]
                    elif vt == 12: V['we'] = 1
                    elif vt == 13: V['mar'] = (V['sp'] + 1) & 0xFFFF
                    elif vt == 14: V['mdr'] = r[4]
                    elif vt == 15: V['we'] = 1
                    elif vt == 16: r[5] = lo; r[4] = hi; fin = True
            else:
                if vt == 4:
                    cnd = 1
                    if (k == K['JMP'] and ir != 0xC3) or (k == K['CALL'] and ir != 0xCD):
                        cnd = cond(cc)
                    V['take'] = cnd
                    if cnd: V['mar'] = V['pc']
                    else: V['pc'] = (V['pc'] + 1) & 0xFFFF
                elif take == 0:
                    if vt == 5: V['pc'] = (V['pc'] + 1) & 0xFFFF
                    elif (k == K['JMP'] and vt == 7) or (k == K['CALL'] and vt == 9): fin = True
                elif vt == 5: V['pc'] = (V['pc'] + 1) & 0xFFFF
                elif vt == 6: V['lo'] = mem_q
                elif vt == 7: V['mar'] = V['pc']
                elif vt == 8: V['pc'] = (V['pc'] + 1) & 0xFFFF
                elif vt == 9: V['hi'] = mem_q
                elif k == K['JMP']: V['pc'] = addr; fin = True
                elif k == K['LXI']: set_pair(pp, addr); fin = True
                elif k == K['LDA']:
                    if vt == 10: V['mar'] = addr
                    elif vt == 12: V['mdr'] = mem_q
                    elif vt == 13: r[7] = mdr; fin = True
                elif k == K['STA']:
                    if vt == 10: V['mar'] = addr
                    elif vt == 11: V['mdr'] = r[7]
                    elif vt == 12: V['we'] = 1
                    elif vt == 13: fin = True
                elif k == K['LHLD']:
                    if vt == 10: V['mar'] = addr
                    elif vt == 12: r[5] = mem_q
                    elif vt == 13: V['mar'] = (addr + 1) & 0xFFFF
                    elif vt == 15: r[4] = mem_q
                    elif vt == 16: fin = True
                elif k == K['SHLD']:
                    if vt == 10: V['mar'] = addr
                    elif vt == 11: V['mdr'] = r[5]
                    elif vt == 12: V['we'] = 1
                    elif vt == 13: V['mar'] = (addr + 1) & 0xFFFF
                    elif vt == 14: V['mdr'] = r[4]
                    elif vt == 15: V['we'] = 1
                    elif vt == 16: fin = True
                else:
                    if vt == 10: V['mar'] = (V['sp'] - 1) & 0xFFFF
                    elif vt == 11: V['mdr'] = V['pc'] >> 8
                    elif vt == 12: V['we'] = 1
                    elif vt == 13: V['mar'] = (V['sp'] - 2) & 0xFFFF
                    elif vt == 14: V['mdr'] = V['pc'] & 0xFF
                    elif vt == 15: V['we'] = 1
                    elif vt == 16: V['sp'] = (V['sp'] - 2) & 0xFFFF; V['pc'] = addr
                    elif vt == 18: fin = True
        if V['halt']: pass
        elif fin: vt = 1
        elif vt < 18: vt += 1
        # copia de regreso
        self.rg = r; self.pc = V['pc']; self.sp = V['sp']; self.mar = V['mar']; self.mdr = V['mdr']
        self.ir = V['ir']; self.lo = V['lo']; self.hi = V['hi']
        self.fs, self.fz, self.fp, self.fcy = V['s'], V['z'], V['p'], V['cy']
        self.take = V['take']; self.halt = V['halt']; self.t = vt
        if V['we']:
            self.mem[self.mar] = self.mdr         # escritura en el siguiente ciclo de reloj

    def state(self):
        return (self.pc, self.sp, tuple(self.rg[i] for i in (0, 1, 2, 3, 4, 5, 7)),
                (self.fs, self.fz, self.fp, self.fcy), self.t, bool(self.halt))


def ref_state(c):
    return (c.pc, c.sp, tuple(c.r[i] for i in (0, 1, 2, 3, 4, 5, 7)), (c.s, c.z, c.p, c.cy),
            c.t, c.halt)


def compare(mem_init, sw=0, maxn=200000, setup=None):
    m1 = list(mem_init); m2 = list(mem_init)
    a = R.CPU(m1, sw=sw); b = VCPU(m2, sw=sw)
    if setup: setup(a, b)
    n = 0
    while not a.halt and n < maxn:
        a.step(); b.step(); n += 1
        assert ref_state(a) == b.state(), (n, hex(a.ir), ref_state(a), b.state())
        assert m1 == m2, ('memoria', n, hex(a.ir))
    assert a.out3 == b.out3 and a.out4 == b.out4
    return n


if __name__ == '__main__':
    import random
    random.seed(1)
    # cada codigo con registros, banderas y pila al azar, condicion cumplida o no
    total = 0
    for op in range(256):
        for trial in range(12):
            mem = [random.randrange(256) for _ in range(65536)]
            mem[0x0800] = op
            mem[0x0803] = 0x76                    # HLT despues (si no salta)
            regs = [random.randrange(256) for _ in range(8)]
            fl = [random.randrange(2) for _ in range(4)]
            sp = random.randrange(65536)
            def setup(a, b, regs=regs, fl=fl, sp=sp):
                a.r = list(regs); b.rg = list(regs)
                a.s, a.z, a.p, a.cy = fl; b.fs, b.fz, b.fp, b.fcy = fl
                a.sp = sp; b.sp = sp
            m1 = list(mem); m2 = list(mem)
            a = R.CPU(m1, sw=0x5A); b = VCPU(m2, sw=0x5A); setup(a, b)
            if trial % 2: a.inq = [0x41, 0x0D]; b.inq = [0x41, 0x0D]
            for n in range(40):                   # una o dos instrucciones
                a.step(); b.step()
                assert ref_state(a) == b.state(), (hex(op), n, ref_state(a), b.state())
                assert m1 == m2, ('memoria', hex(op), n)
                if a.halt: break
            total += 1
    print('codigos al azar: %d casos iguales al modelo' % total)
    for name, prog, sw in [('precargado', R.PRE, 0), ('200x150', R.MUL16, 0), ('mensaje', R.MSG, 0),
                           ('copia 12-4', R.COPY, 0), ('PUSH/POP', R.PUSHPOP, 0),
                           ('IN 01', ['0800 IN 01', 'CMA', 'OUT 03', 'HLT'], 0x5A)]:
        mem = [0] * 65536
        if name == 'copia 12-4':
            for i in range(256): mem[0x2000 + i] = (i * 7 + 3) & 0xFF
        R.assemble_lines(prog, mem)
        n = compare(mem, sw=sw)
        print('%-11s igual al modelo en %d estados' % (name, n))
    print('VHDL (copia) = modelo: OK')
