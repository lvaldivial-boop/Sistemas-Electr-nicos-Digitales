# -*- coding: utf-8 -*-
"""
Tabla del conjunto de instrucciones (subconjunto del MC68HC11) que ejecuta
el procesador microprogramado.  La comparten el microensamblador
(microcodigo.py), el ensamblador (ensamblador.py) y el simulador.

Cada entrada:  (mnemonico, modo, pagina, opcode, clase, parametros)
  modo   : INH, IMM8, IMM16, DIR, EXT, IDX, REL
  pagina : 1 (opcode normal) o 2 (prefijo $18)
"""

ISA = []


def _add(mn, modo, op, clase, pag=1, **kw):
    ISA.append(dict(mn=mn, modo=modo, pag=pag, op=op, clase=clase, **kw))


# ---------------------------------------------------------------- ALU 8 bits
# lo-nibble -> (nombre, operacion)
ALU8_OPS = {
    0x0: 'SUB', 0x1: 'CMP', 0x2: 'SBC', 0x4: 'AND', 0x5: 'BIT', 0x6: 'LDA',
    0x7: 'STA', 0x8: 'EOR', 0x9: 'ADC', 0xA: 'ORA', 0xB: 'ADD',
}
_MODOS8 = {0x00: 'IMM8', 0x10: 'DIR', 0x20: 'IDX', 0x30: 'EXT'}
for acc, base in (('A', 0x80), ('B', 0xC0)):
    for off, modo in _MODOS8.items():
        for lo, op in ALU8_OPS.items():
            if op == 'STA' and modo == 'IMM8':
                continue
            # SUBA, ADDB, ... ; LDA/STA -> LDAA, LDAB, STAA, STAB
            mn = op + acc
            _add(mn, modo, base + off + lo, 'ALU8', acc=acc, oper=op)

# ---------------------------------------------------------------- 16 bits
# (mnemonico, registro, operacion, {modo: opcode}, pagina)
CARGAS16 = [
    ('LDD', 'D', 'LD', {'IMM16': 0xCC, 'DIR': 0xDC, 'IDX': 0xEC, 'EXT': 0xFC}, 1),
    ('STD', 'D', 'ST', {'DIR': 0xDD, 'IDX': 0xED, 'EXT': 0xFD}, 1),
    ('LDX', 'X', 'LD', {'IMM16': 0xCE, 'DIR': 0xDE, 'IDX': 0xEE, 'EXT': 0xFE}, 1),
    ('STX', 'X', 'ST', {'DIR': 0xDF, 'IDX': 0xEF, 'EXT': 0xFF}, 1),
    ('LDS', 'SP', 'LD', {'IMM16': 0x8E, 'DIR': 0x9E, 'IDX': 0xAE, 'EXT': 0xBE}, 1),
    ('STS', 'SP', 'ST', {'DIR': 0x9F, 'IDX': 0xAF, 'EXT': 0xBF}, 1),
    ('LDY', 'Y', 'LD', {'IMM16': 0xCE, 'DIR': 0xDE, 'EXT': 0xFE}, 2),
    ('STY', 'Y', 'ST', {'DIR': 0xDF, 'EXT': 0xFF}, 2),
]
for mn, reg, oper, modos, pag in CARGAS16:
    for modo, op in modos.items():
        _add(mn, modo, op, 'MEM16', pag=pag, reg=reg, oper=oper)

# ---------------------------------------------------------------- aritmética de 16 bits
ARIT16 = [
    ('ADDD', 'D', 'ADD', {'IMM16': 0xC3, 'DIR': 0xD3, 'IDX': 0xE3, 'EXT': 0xF3}, 1),
    ('SUBD', 'D', 'SUB', {'IMM16': 0x83, 'DIR': 0x93, 'IDX': 0xA3, 'EXT': 0xB3}, 1),
    ('CPX', 'X', 'CMP', {'IMM16': 0x8C, 'DIR': 0x9C, 'IDX': 0xAC, 'EXT': 0xBC}, 1),
    ('CPY', 'Y', 'CMP', {'IMM16': 0x8C, 'DIR': 0x9C, 'EXT': 0xBC}, 2),
]
for mn, reg, oper, modos, pag in ARIT16:
    for modo, op in modos.items():
        _add(mn, modo, op, 'ARIT16', pag=pag, reg=reg, oper=oper)

# ---------------------------------------------------------------- lectura-modificación-escritura
RMW_OPS = {0x0: 'NEG', 0x3: 'COM', 0x4: 'LSR', 0x6: 'ROR', 0x7: 'ASR',
           0x8: 'ASL', 0x9: 'ROL', 0xA: 'DEC', 0xC: 'INC', 0xD: 'TST', 0xF: 'CLR'}
for lo, op in RMW_OPS.items():
    _add(op + 'A', 'INH', 0x40 + lo, 'RMW', dest='A', oper=op)
    _add(op + 'B', 'INH', 0x50 + lo, 'RMW', dest='B', oper=op)
    _add(op, 'IDX', 0x60 + lo, 'RMW', dest='M', oper=op)
    _add(op, 'EXT', 0x70 + lo, 'RMW', dest='M', oper=op)

# ---------------------------------------------------------------- saltos
BRANCHES = {
    0x20: 'BRA', 0x21: 'BRN', 0x22: 'BHI', 0x23: 'BLS', 0x24: 'BCC', 0x25: 'BCS',
    0x26: 'BNE', 0x27: 'BEQ', 0x28: 'BVC', 0x29: 'BVS', 0x2A: 'BPL', 0x2B: 'BMI',
    0x2C: 'BGE', 0x2D: 'BLT', 0x2E: 'BGT', 0x2F: 'BLE',
}
for op, mn in BRANCHES.items():
    _add(mn, 'REL', op, 'BRANCH')
_add('BSR', 'REL', 0x8D, 'BSR')
_add('JMP', 'IDX', 0x6E, 'JMP')
_add('JMP', 'EXT', 0x7E, 'JMP')
_add('JSR', 'DIR', 0x9D, 'JSR')
_add('JSR', 'IDX', 0xAD, 'JSR')
_add('JSR', 'EXT', 0xBD, 'JSR')

# ---------------------------------------------------------------- inherentes varias
INHERENTES = {
    0x01: 'NOP', 0x02: 'IDIV', 0x04: 'LSRD', 0x05: 'ASLD', 0x06: 'TAP', 0x07: 'TPA', 0x08: 'INX', 0x09: 'DEX', 0x0A: 'CLV',
    0x0B: 'SEV', 0x0C: 'CLC', 0x0D: 'SEC', 0x0E: 'CLI', 0x0F: 'SEI', 0x10: 'SBA',
    0x11: 'CBA', 0x16: 'TAB', 0x17: 'TBA', 0x1B: 'ABA', 0x30: 'TSX', 0x31: 'INS',
    0x32: 'PULA', 0x33: 'PULB', 0x34: 'DES', 0x35: 'TXS', 0x36: 'PSHA', 0x37: 'PSHB',
    0x38: 'PULX', 0x39: 'RTS', 0x3A: 'ABX', 0x3B: 'RTI', 0x3C: 'PSHX', 0x3D: 'MUL',
    0x3F: 'SWI', 0x8F: 'XGDX',
}
for op, mn in INHERENTES.items():
    _add(mn, 'INH', op, 'MISC')
INHERENTES_P2 = {0x08: 'INY', 0x09: 'DEY', 0x30: 'TSY', 0x35: 'TYS', 0x38: 'PULY',
                 0x3A: 'ABY', 0x3C: 'PSHY', 0x8F: 'XGDY'}
for op, mn in INHERENTES_P2.items():
    _add(mn, 'INH', op, 'MISC', pag=2)

# alias comunes
ALIAS = {'LSLA': 'ASLA', 'LSLB': 'ASLB', 'LSL': 'ASL', 'LSLD': 'ASLD', 'BHS': 'BCC', 'BLO': 'BCS'}


def por_mnemonico():
    t = {}
    for e in ISA:
        t.setdefault(e['mn'], {})[e['modo']] = e
    return t


if __name__ == '__main__':
    p1 = sorted(e['op'] for e in ISA if e['pag'] == 1)
    assert len(p1) == len(set(p1)), 'opcodes repetidos'
    p2 = sorted(e['op'] for e in ISA if e['pag'] == 2)
    assert len(p2) == len(set(p2))
    print(len(ISA), 'instrucciones;', len(p1), 'pagina 1,', len(p2), 'pagina 2')
