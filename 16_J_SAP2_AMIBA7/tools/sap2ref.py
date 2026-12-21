#!/usr/bin/env python3
"""Modelo de referencia del SAP-2 (Malvino & Brown cap. 11) tal como se implementa en VHDL.
CPU estado-T por estado-T, ensamblador de una linea y desensamblador con el mismo formato."""

# (nombre, r1, r2, imm(0 ninguno,1 byte,2 direccion), opcode, estados)
TABLE = [
 ('ADD','B',' ',0,0x80,4), ('ADD','C',' ',0,0x81,4), ('ANA','B',' ',0,0xA0,4), ('ANA','C',' ',0,0xA1,4),
 ('ANI',' ',' ',1,0xE6,7), ('CALL',' ',' ',2,0xCD,18), ('CMA',' ',' ',0,0x2F,4),
 ('DCR','A',' ',0,0x3D,4), ('DCR','B',' ',0,0x05,4), ('DCR','C',' ',0,0x0D,4), ('HLT',' ',' ',0,0x76,5),
 ('IN',' ',' ',1,0xDB,10), ('INR','A',' ',0,0x3C,4), ('INR','B',' ',0,0x04,4), ('INR','C',' ',0,0x0C,4),
 ('JM',' ',' ',2,0xFA,10), ('JMP',' ',' ',2,0xC3,10), ('JNZ',' ',' ',2,0xC2,10), ('JZ',' ',' ',2,0xCA,10),
 ('LDA',' ',' ',2,0x3A,13), ('MOV','A','B',0,0x78,4), ('MOV','A','C',0,0x79,4), ('MOV','B','A',0,0x47,4),
 ('MOV','B','C',0,0x41,4), ('MOV','C','A',0,0x4F,4), ('MOV','C','B',0,0x48,4), ('MVI','A',' ',1,0x3E,7),
 ('MVI','B',' ',1,0x06,7), ('MVI','C',' ',1,0x0E,7), ('NOP',' ',' ',0,0x00,4), ('ORA','B',' ',0,0xB0,4),
 ('ORA','C',' ',0,0xB1,4), ('ORI',' ',' ',1,0xF6,7), ('OUT',' ',' ',1,0xD3,10), ('RAL',' ',' ',0,0x17,4),
 ('RAR',' ',' ',0,0x1F,4), ('RET',' ',' ',0,0xC9,10), ('STA',' ',' ',2,0x32,13), ('SUB','B',' ',0,0x90,4),
 ('SUB','C',' ',0,0x91,4), ('XRA','B',' ',0,0xA8,4), ('XRA','C',' ',0,0xA9,4), ('XRI',' ',' ',1,0xEE,7),
]
assert len(TABLE) == 43   # 42 del libro + NOP

def ishex(s): return len(s) > 0 and all(c in '0123456789ABCDEF' for c in s)

def tokenize(line):
    toks, cur = [], ''
    for ch in line.upper():
        if ch in ' ,:\t':
            if cur: toks.append(cur); cur = ''
        else:
            cur += ch
    if cur: toks.append(cur)
    return toks

def match(mn, ops):
    for i, (n, r1, r2, imm, opc, st) in enumerate(TABLE):
        if n != mn: continue
        need = (r1 != ' ') + (r2 != ' ') + (imm != 0)
        if need != len(ops): continue
        k = 0; ok = True
        if r1 != ' ':
            ok &= ops[k] == r1; k += 1
        if r2 != ' ':
            ok &= ops[k] == r2; k += 1
        val = 0
        if imm:
            ok &= ishex(ops[k]) and len(ops[k]) <= (2 if imm == 1 else 4)
            if ok: val = int(ops[k], 16)
        if ok:
            b = [opc]
            if imm == 1: b.append(val & 0xFF)
            if imm == 2: b += [val & 0xFF, val >> 8]
            return b
    return None

def disasm(addr, mem):
    op = mem[addr & 0xFFFF]
    ent = next((e for e in TABLE if e[4] == op), None)
    b1 = mem[(addr + 1) & 0xFFFF]; b2 = mem[(addr + 2) & 0xFFFF]
    ln = [' '] * 25
    def put(p, s):
        for j, c in enumerate(s): ln[p + j] = c
    put(0, f'{addr:04X}'); put(4, ':'); put(6, f'{op:02X}')
    if ent is None:
        put(16, '???'); return ''.join(ln).rstrip(), 1
    n, r1, r2, imm, opc, st = ent
    if imm >= 1: put(9, f'{b1:02X}')
    if imm == 2: put(12, f'{b2:02X}')
    put(16, n)
    if r1 != ' ' and r2 != ' ': put(21, f'{r1},{r2}')
    elif r1 != ' ' and imm == 1: put(21, f'{r1},{b1:02X}')
    elif r1 != ' ': put(21, r1)
    elif imm == 1: put(21, f'{b1:02X}')
    elif imm == 2: put(21, f'{b2:02X}{b1:02X}')
    return ''.join(ln).rstrip(), 1 + imm

class CPU:
    def __init__(self, mem, start=0x0800, sw=0):
        self.m = mem; self.sw = sw; self.reset(start)
        self.out3 = []; self.out4 = []
    def reset(self, start):
        self.pc = start; self.t = 1; self.a = self.b = self.c = 0; self.s = self.z = 0
        self.mar = 0; self.mdr = 0; self.ir = 0; self.lo = self.hi = 0; self.halt = False; self.take = True
    def flags(self, v):
        v &= 0xFF; self.s = v >> 7; self.z = int(v == 0); return v
    def reg(self, code): return {7: self.a, 0: self.b, 1: self.c}[code]
    def setreg(self, code, v):
        if code == 7: self.a = v
        elif code == 0: self.b = v
        elif code == 1: self.c = v
    def cls(self):
        op = self.ir
        e = next((x for x in TABLE if x[4] == op), None)
        return e
    def step(self):
        """un estado T (equivale a un pulso en_r)"""
        if self.halt: return
        t = self.t; op = self.ir; nxt = t + 1; end = False
        if t == 1: self.mar = self.pc
        elif t == 2: self.pc = (self.pc + 1) & 0xFFFF
        elif t == 3: self.ir = self.m[self.mar]
        else:
            e = self.cls(); n = e[0] if e else 'NOP'; imm = e[3] if e else 0
            dst = (op >> 3) & 7; src = op & 7
            if n in ('ADD', 'SUB', 'ANA', 'ORA', 'XRA', 'INR', 'DCR', 'MOV', 'CMA', 'RAL', 'RAR', 'NOP'):
                if n == 'ADD': self.a = self.flags(self.a + self.reg(src))
                if n == 'SUB': self.a = self.flags(self.a - self.reg(src))
                if n == 'ANA': self.a = self.flags(self.a & self.reg(src))
                if n == 'ORA': self.a = self.flags(self.a | self.reg(src))
                if n == 'XRA': self.a = self.flags(self.a ^ self.reg(src))
                if n == 'INR': self.setreg(dst, self.flags(self.reg(dst) + 1))
                if n == 'DCR': self.setreg(dst, self.flags(self.reg(dst) - 1))
                if n == 'MOV': self.setreg(dst, self.reg(src))
                if n == 'CMA': self.a = (~self.a) & 0xFF
                if n == 'RAL': self.a = ((self.a << 1) | (self.a >> 7)) & 0xFF
                if n == 'RAR': self.a = ((self.a >> 1) | ((self.a & 1) << 7)) & 0xFF
                end = True
            elif n in ('MVI', 'ANI', 'ORI', 'XRI'):
                if t == 4: self.mar = self.pc
                elif t == 5: self.pc = (self.pc + 1) & 0xFFFF
                elif t == 6: self.mdr = self.m[self.mar]
                elif t == 7:
                    if n == 'MVI': self.setreg(dst, self.mdr)
                    if n == 'ANI': self.a = self.flags(self.a & self.mdr)
                    if n == 'ORI': self.a = self.flags(self.a | self.mdr)
                    if n == 'XRI': self.a = self.flags(self.a ^ self.mdr)
                    end = True
            elif n in ('JMP', 'JZ', 'JNZ', 'JM', 'LDA', 'STA', 'CALL'):
                if t == 4:
                    self.take = {'JZ': self.z == 1, 'JNZ': self.z == 0, 'JM': self.s == 1}.get(n, True)
                if not self.take:                  # salto condicional no tomado: 7 estados
                    if t in (4, 5): self.pc = (self.pc + 1) & 0xFFFF
                    if t == 7: end = True
                else:
                    if t == 4: self.mar = self.pc
                    elif t == 5: self.pc = (self.pc + 1) & 0xFFFF
                    elif t == 6: self.lo = self.m[self.mar]
                    elif t == 7: self.mar = self.pc
                    elif t == 8: self.pc = (self.pc + 1) & 0xFFFF
                    elif t == 9: self.hi = self.m[self.mar]
                    elif n in ('JMP', 'JZ', 'JNZ', 'JM'):
                        self.pc = (self.hi << 8) | self.lo; end = True        # t10
                    elif n == 'LDA':
                        if t == 10: self.mar = (self.hi << 8) | self.lo
                        elif t == 12: self.mdr = self.m[self.mar]
                        elif t == 13: self.a = self.mdr; end = True
                    elif n == 'STA':
                        if t == 10: self.mar = (self.hi << 8) | self.lo
                        elif t == 11: self.mdr = self.a
                        elif t == 12: self.m[self.mar] = self.mdr
                        elif t == 13: end = True
                    elif n == 'CALL':
                        if t == 10: self.mar = 0xFFFE
                        elif t == 11: self.mdr = self.pc & 0xFF
                        elif t == 12: self.m[self.mar] = self.mdr
                        elif t == 13: self.mar = 0xFFFF
                        elif t == 14: self.mdr = self.pc >> 8
                        elif t == 15: self.m[self.mar] = self.mdr
                        elif t == 16: self.pc = (self.hi << 8) | self.lo
                        elif t == 18: end = True
            elif n == 'RET':
                if t == 4: self.mar = 0xFFFE
                elif t == 6: self.lo = self.m[self.mar]
                elif t == 7: self.mar = 0xFFFF
                elif t == 9: self.hi = self.m[self.mar]
                elif t == 10: self.pc = (self.hi << 8) | self.lo; end = True
            elif n in ('IN', 'OUT'):
                if t == 4: self.mar = self.pc
                elif t == 5: self.pc = (self.pc + 1) & 0xFFFF
                elif t == 6: self.mdr = self.m[self.mar]
                elif t == 8:
                    if n == 'IN': self.a = self.sw if self.mdr == 1 else 0
                    else:
                        if self.mdr == 3: self.out3.append(self.a)
                        if self.mdr == 4: self.out4.append(self.a)
                elif t == 10: end = True
            elif n == 'HLT':
                if t == 5: self.halt = True; nxt = 5
        self.t = 1 if end else nxt

def run(mem, start=0x0800, sw=0, maxstates=200000):
    c = CPU(mem, start, sw); n = 0; instr = []
    while not c.halt and n < maxstates:
        if c.t == 1: instr.append(c.pc)
        c.step(); n += 1
    return c, n, instr

def assemble_lines(lines, mem, cur=0x0800):
    out = []
    for line in lines:
        tk = tokenize(line)
        if not tk: continue
        base = 0
        if len(tk[0]) == 4 and ishex(tk[0]):
            cur = int(tk[0], 16); base = 1
        if len(tk) == base: continue
        if len(tk[base]) == 2 and ishex(tk[base]):
            bs = [int(x, 16) for x in tk[base:]]
        else:
            bs = match(tk[base], tk[base + 1:])
            assert bs is not None, line
        for i, v in enumerate(bs): mem[(cur + i) & 0xFFFF] = v
        out.append(disasm(cur, mem)[0]); cur += len(bs)
    return out, cur

if __name__ == '__main__':
    # tiempos por instruccion
    for e in TABLE:
        mem = [0] * 65536
        bs = [e[4]] + ([0x05] if e[3] == 1 else []) + ([0x00, 0x09] if e[3] == 2 else [])
        if e[0] == 'RET':
            mem[0xFFFE] = 0x00; mem[0xFFFF] = 0x09
        for i, v in enumerate(bs): mem[0x0800 + i] = v
        c = CPU(mem); c.z = 1 if e[0] == 'JZ' else 0; c.s = 1 if e[0] == 'JM' else 0
        n = 0
        while True:
            c.step(); n += 1
            if c.t == 1 or c.halt: break
        assert n == e[5], (e, n)
    print('estados T por instruccion: OK (43 instrucciones)')

    mem = [0] * 65536
    mult = ['0800 MVI A,00', 'MVI B,0C', 'MVI C,08', 'ADD B', 'DCR C', 'JNZ 0806', 'OUT 03', 'HLT']
    lst, _ = assemble_lines(mult, mem)
    print('\n'.join(lst))
    c, n, _ = run(mem)
    print('multiplicacion 12x8 -> OUT3 =', [hex(x) for x in c.out3], 'estados', n)
    assert c.out3 == [0x60]

    mem = [0] * 65536
    div = ['0800 MVI A,14', 'MVI B,06', 'MVI C,00', 'SUB B', 'JM 080E', 'INR C', 'JMP 0806',
           'ADD B', 'MOV B,A', 'MOV A,C', 'OUT 03', 'MOV A,B', 'OUT 03', 'HLT']
    lst, _ = assemble_lines(div, mem)
    print('\n'.join(lst))
    c, n, _ = run(mem)
    print('division 20/6 -> OUT3 =', [hex(x) for x in c.out3], 'estados', n)
    assert c.out3 == [3, 2]

    mem = [0] * 65536
    hola = ['0800 MVI A,48', 'CALL 0820', 'MVI A,4F', 'CALL 0820', 'MVI A,4C', 'CALL 0820', 'MVI A,41',
            'CALL 0820', 'HLT', '0820 OUT 04', 'RET']
    lst, _ = assemble_lines(hola, mem)
    print('\n'.join(lst))
    c, n, _ = run(mem)
    print('hola ->', ''.join(chr(x) for x in c.out4), 'estados', n)
    assert c.out4 == [ord(x) for x in 'HOLA']
    # switches: IN 01 ; OUT 03
    mem = [0] * 65536
    assemble_lines(['0800 IN 01', 'CMA', 'OUT 03', 'HLT'], mem)
    c, n, _ = run(mem, sw=0x0F)
    assert c.out3 == [0xF0]
    print('todo OK')
