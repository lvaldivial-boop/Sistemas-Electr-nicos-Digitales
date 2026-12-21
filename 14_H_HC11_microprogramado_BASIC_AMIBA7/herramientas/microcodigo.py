# -*- coding: utf-8 -*-
"""
Microensamblador del procesador tipo 68HC11 (Savage & Vázquez, cap. 5-6, ap. B).

Define el formato de la micropalabra, escribe las microrrutinas de cada
instrucción con la filosofía de las cartas ASM del libro y las coloca en la
memoria de microprograma de 4096 palabras:

    * Salto de transformación:  dirección = opcode << 4   (16 palabras/opcode)
    * 000-001 Reset, 002-003 ciclo Fetch (como en el libro)
    * Las microrrutinas largas continúan en "huecos" de opcodes no usados.

Genera:
    ../vhdl/microprograma_pkg.vhd   (ROM, mapa de la página 2, vectores Av,
                                     constantes de campos y función de decodificación)
    ../doc/microprograma.lst        (listado legible)

Uso:  python3 microcodigo.py
"""
import os
from isa import ISA, BRANCHES

# ============================================================ FORMATO
# (nombre, ancho)  del bit 0 hacia arriba
CAMPOS = [
    ('LIGA', 12),    # dirección de salto (registro de liga)
    ('INSTR', 2),    # instrucción del secuenciador
    ('PRUEBA', 4),   # variable a probar (lógica de selección)
    ('VF', 1),       # verdadero/falso
    ('FTE', 4),      # fuente del bus de datos interno (16 bits)
    ('FDIR', 3),     # fuente del bus de direcciones interno (16 bits)
    ('VEC', 4),      # nibble bajo del vector $FFFx
    ('CBD', 1),      # carga registro de direcciones
    ('AS', 1),       # habilita memoria externa
    ('ESC', 1),      # 1 = escritura (R/W = 0)
    ('BD', 1),       # buffer de datos: 0 parte baja, 1 parte alta
    ('CPC', 3),      # control PC
    ('CSP', 3),      # control apuntador de pila
    ('CX', 3),       # control índice X
    ('CY', 3),       # control índice Y
    ('CRA', 3),      # control registro auxiliar
    ('CA', 2),       # control acumulador A
    ('CB', 2),       # control acumulador B
    ('PAG2', 1),     # activa página 2 (prefijo $18)
    ('UCI', 2),      # 1 borra IRQ pendiente, 2 borra XIRQ, 3 ambas
    ('USEL', 4),     # selección de operandos de la UPA
    ('UOP', 4),      # operación de la UPA
    ('SELMUX', 2),   # acarreo de entrada a la UPA
    ('HAB', 1),      # guarda resultado y banderas de la UPA
    ('UQ', 2),       # registro de corrimiento Q
    ('UCNT', 2),     # contador de la UPA
    ('FC', 3), ('FV', 3), ('FZ', 3), ('FN', 3),   # registro de estados
    ('FH', 2), ('FI', 2), ('FX', 2), ('FS', 2),
]
ANCHO = sum(a for _, a in CAMPOS)
ANCHO_ROM = (ANCHO + 3) // 4 * 4         # múltiplo de 4 para literales hex
POS = {}
_b = 0
for _n, _a in CAMPOS:
    POS[_n] = (_b, _a)
    _b += _a

# ------------------------------------------------------------ codificaciones
# Secuenciador (tabla del libro)
CONTINUA, SALTO_COND, TRANSFORMACION, SALTO_INT = 0, 1, 2, 3
# Lógica de selección: campo PRUEBA
P_QX, P_C, P_V, P_Z, P_N, P_CZ, P_VN, P_ZVN, P_D7, P_INT, P_QO, P_FC = range(12)
# Fuentes del bus de datos interno
FTE = dict(CERO=0, A=1, B=2, D=3, X=4, Y=5, SP=6, PC=7, RA=8, MEM=9,
           UPA_L=10, UPA_H=11, CCR=12, UPA_Q=13, MEM_SX=14)
# Fuentes del bus de direcciones
FDIR = dict(PC=0, X=1, Y=2, SP=3, RA=4, VEC=5)
# Registros contadores de 16 bits
R_MANT, R_INC, R_DEC, R_LDL, R_LDH, R_LD16, R_CLR, R_SUMA = range(8)
# Acumuladores
A_MANT, A_LDL, A_LDH = 0, 1, 2
# UPA: operandos (R, S).  D = parte baja del bus, DH = parte alta del bus
USEL = dict(D_A=0, D_B=1, B_A=2, B_Y=3, CERO_D=4, A_B=5, Q_D=6, Q_DH=7,
            B_D=8, A_DH=9, DH_A=10)
# UPA: operaciones
UOP = dict(ADD=0, SUB=1, AND=2, OR=3, EOR=4, COM=5, NEG=6, INC=7, DEC=8,
           ASL=9, LSR=10, ROL=11, ROR=12, ASR=13, PASS=14)
# Acarreo de entrada
CIN_0, CIN_1, CIN_CCR, CIN_UPA = 0, 1, 2, 3
# Registro de estados (fuentes)
F_MANT, F_0, F_1, F_UPA = 0, 1, 2, 3
F_BUS = 4        # bit correspondiente del bus (C:0 V:1 Z:2 N:3)
F_C_B7 = 5       # C <- bus(7)            (MUL)
F_Z16, F_Z8 = 5, 6   # Z <- bus16 = 0 / bus8 = 0
F_N15, F_N7 = 5, 6   # N <- bus(15) / bus(7)
F_V_NC = 5           # V <- N xor C (valores actuales del CCR)
FH_UPA, FH_BUS = 1, 2
FI_0, FI_1, FI_BUS = 1, 2, 3   # (también para X y S)

ACC_CTRL = {'A': 'CA', 'B': 'CB'}
REG_CTRL = {'X': 'CX', 'Y': 'CY', 'SP': 'CSP', 'PC': 'CPC', 'RA': 'CRA'}


# ============================================================ utilidades
def m(*partes, **kw):
    """Une varias micro-operaciones en una micropalabra (detecta conflictos)."""
    w = {}
    for p in list(partes) + [kw]:
        for k, v in p.items():
            if k in w and w[k] != v:
                raise ValueError('conflicto en campo %s: %r vs %r' % (k, w[k], v))
            w[k] = v
    return w


def cbd(fuente):                      # Registro de direcciones <- fuente
    return dict(FDIR=FDIR[fuente], CBD=1)


def vec(n):                           # Registro de direcciones <- $FFFn
    return dict(FDIR=FDIR['VEC'], VEC=n, CBD=1)


def leer(**kw):                       # ciclo de lectura de memoria
    return m(dict(AS=1, FTE=FTE['MEM']), kw)


def escribir(fuente, bd=0, **kw):     # ciclo de escritura de memoria
    return m(dict(AS=1, ESC=1, FTE=FTE[fuente], BD=bd), kw)


def palabra_fetch():
    """Último estado de toda instrucción: Reg.Dir <- PC y salto a fetch1."""
    return m(cbd('PC'), INSTR=SALTO_COND, PRUEBA=P_QX, VF=0, LIGA='FETCH1')


def fin(palabras, revisa_int=True):
    """Agrega la revisión de interrupciones y el nuevo ciclo fetch."""
    p = [dict(w) for w in palabras]
    if revisa_int:
        # (si el último estado cambia I o X, la revisión va en un estado aparte
        #  para que use el valor nuevo de la máscara, p. ej. SEI)
        if (p and p[-1].get('INSTR', 0) == CONTINUA and 'LIGA' not in p[-1]
                and 'FI' not in p[-1] and 'FX' not in p[-1]):
            p[-1].update(INSTR=SALTO_INT, PRUEBA=P_INT, VF=1)
        else:
            p.append(dict(INSTR=SALTO_INT, PRUEBA=P_INT, VF=1))
    p.append(palabra_fetch())
    return p


def push(fuente, bd=0):
    return [cbd('SP'), escribir(fuente, bd, CSP=R_DEC)]


def pull(destinos):
    """destinos: lista de dicts con la carga a realizar con el dato leído."""
    p = [dict(CSP=R_INC)]
    for i, d in enumerate(destinos):
        p.append(cbd('SP'))
        extra = dict(CSP=R_INC) if i < len(destinos) - 1 else {}
        p.append(leer(**m(d, extra)))
    return p


def dir_efectiva(modo):
    """Deja la dirección efectiva en el registro auxiliar RA."""
    if modo == 'EXT':
        return [cbd('PC'), leer(BD=1, CRA=R_LDH, CPC=R_INC),
                cbd('PC'), leer(CRA=R_LDL, CPC=R_INC)]
    if modo == 'DIR':
        return [cbd('PC'), leer(CRA=R_LD16, CPC=R_INC)]
    if modo == 'IDX':
        return [cbd('PC'), leer(CRA=R_LD16, CPC=R_INC),
                dict(FDIR=FDIR['X'], CRA=R_SUMA)]
    raise ValueError(modo)


BANDERAS_NZVC = dict(FN=F_UPA, FZ=F_UPA, FV=F_UPA, FC=F_UPA)
BANDERAS_HNZVC = dict(FH=FH_UPA, **BANDERAS_NZVC)
BANDERAS_NZV = dict(FN=F_UPA, FZ=F_UPA, FV=F_UPA)
BANDERAS_CARGA8 = dict(FN=F_N7, FZ=F_Z8, FV=F_0)
BANDERAS_CARGA16 = dict(FN=F_N15, FZ=F_Z16, FV=F_0)


# ============================================================ microrrutinas
def mr_alu8(e):
    acc, op, modo = e['acc'], e['oper'], e['modo']
    ctrl = ACC_CTRL[acc]
    if modo == 'IMM8':
        pre, lect = [cbd('PC')], dict(CPC=R_INC)
    else:
        pre, lect = dir_efectiva(modo) + [cbd('RA')], {}
    if op == 'STA':
        return fin(pre + [escribir(acc, **BANDERAS_CARGA8)])
    if op == 'LDA':
        return fin(pre + [leer(**m(lect, {ctrl: A_LDL}, BANDERAS_CARGA8))])
    alu = {'SUB': ('SUB', CIN_0, BANDERAS_NZVC, True),
           'CMP': ('SUB', CIN_0, BANDERAS_NZVC, False),
           'SBC': ('SUB', CIN_CCR, BANDERAS_NZVC, True),
           'AND': ('AND', CIN_0, BANDERAS_NZV, True),
           'BIT': ('AND', CIN_0, BANDERAS_NZV, False),
           'EOR': ('EOR', CIN_0, BANDERAS_NZV, True),
           'ORA': ('OR', CIN_0, BANDERAS_NZV, True),
           'ADD': ('ADD', CIN_0, BANDERAS_HNZVC, True),
           'ADC': ('ADD', CIN_CCR, BANDERAS_HNZVC, True)}[op]
    uop, cin, band, guarda = alu
    calc = leer(**m(lect, USEL=USEL['D_A' if acc == 'A' else 'D_B'],
                    UOP=UOP[uop], SELMUX=cin, HAB=1))
    res = dict(band)
    if guarda:
        res.update(FTE=FTE['UPA_L'], **{ctrl: A_LDL})
    return fin(pre + [calc, res])


def _carga16(reg, mitad):
    """Control para cargar una mitad de un registro de 16 bits desde memoria."""
    if reg == 'D':
        return dict(CA=A_LDL) if mitad == 'H' else dict(CB=A_LDL)
    c = REG_CTRL[reg]
    return dict(BD=1, **{c: R_LDH}) if mitad == 'H' else {c: R_LDL}


def mr_mem16(e):
    reg, op, modo = e['reg'], e['oper'], e['modo']
    flags = m(dict(FTE=FTE[reg]), BANDERAS_CARGA16)
    if op == 'LD':
        if modo == 'IMM16':
            p = [cbd('PC'), leer(**m(_carga16(reg, 'H'), CPC=R_INC)),
                 cbd('PC'), leer(**m(_carga16(reg, 'L'), CPC=R_INC))]
        else:
            p = dir_efectiva(modo) + [
                cbd('RA'), leer(**m(_carga16(reg, 'H'), CRA=R_INC)),
                cbd('RA'), leer(**_carga16(reg, 'L'))]
        return fin(p + [flags])
    # almacenamiento
    p = dir_efectiva(modo) + [cbd('RA'), escribir(reg, 1, CRA=R_INC),
                              cbd('RA'), escribir(reg, 0)]
    return fin(p + [flags])


def mr_arit16(e):
    """ADDD, SUBD (D) y CPX, CPY (X, Y): dos operaciones de 8 bits en la UPA.
    El operando de memoria queda: parte alta en RA(15..8), parte baja en Q."""
    reg, op, modo = e['reg'], e['oper'], e['modo']
    lee_q = dict(USEL=USEL['CERO_D'], UOP=UOP['PASS'], UQ=1)       # Q <- bus bajo
    if modo == 'IMM16':
        p = [cbd('PC'), leer(BD=1, CRA=R_LDH, CPC=R_INC),
             cbd('PC'), leer(**m(lee_q, CPC=R_INC))]
    else:
        p = dir_efectiva(modo) + [
            m(cbd('RA'), CRA=R_INC),                 # Reg.Dir <- dir, RA <- dir+1
            m(leer(BD=1, CRA=R_LDH), cbd('RA')),     # RA alta <- M alta ; Reg.Dir <- dir+1
            leer(**lee_q)]                           # Q <- M baja
    uop = UOP['ADD'] if op == 'ADD' else UOP['SUB']
    q_alta = dict(FTE=FTE['RA'], USEL=USEL['Q_DH'], UOP=UOP['PASS'], UQ=1)   # Q <- RA alta
    if reg == 'D':
        p += [dict(FTE=FTE['B'], USEL=USEL['Q_D'], UOP=uop, SELMUX=CIN_0, HAB=1),
              dict(FTE=FTE['UPA_L'], CB=A_LDL),
              q_alta,
              dict(FTE=FTE['A'], USEL=USEL['Q_D'], UOP=uop, SELMUX=CIN_UPA, HAB=1),
              dict(FTE=FTE['UPA_L'], CA=A_LDL, FN=F_UPA, FV=F_UPA, FC=F_UPA),
              dict(FTE=FTE['D'], FZ=F_Z16)]
    else:                                            # CPX / CPY: sólo banderas
        p += [dict(FTE=FTE[reg], USEL=USEL['Q_D'], UOP=uop, SELMUX=CIN_0, HAB=1),
              dict(FTE=FTE['UPA_L'], CRA=R_LDL),
              q_alta,
              dict(FTE=FTE[reg], USEL=USEL['Q_DH'], UOP=uop, SELMUX=CIN_UPA, HAB=1),
              dict(FTE=FTE['UPA_H'], CRA=R_LDH, FN=F_UPA, FV=F_UPA, FC=F_UPA),
              dict(FTE=FTE['RA'], FZ=F_Z16)]
    return fin(p)


def mr_idiv():
    """IDIV: X <- D / X , D <- residuo.  División con restauración de 16 pasos
    (dos lazos de 8 con el contador de la UPA).  El dividendo se corre en X,
    donde van quedando los bits del cociente; divisor en A:B; residuo en RA."""
    p = [dict(FTE=FTE['X'], FZ=F_Z16),
         dict(INSTR=SALTO_COND, PRUEBA=P_Z, VF=1, LIGA='IDIV_0'),        # X = 0
         dict(FTE=FTE['X'], USEL=USEL['Q_DH'], UOP=UOP['PASS'], HAB=1),
         dict(INSTR=SALTO_COND, PRUEBA=P_D7, VF=1, LIGA='IDIV_G'),       # X >= $8000
         dict(FTE=FTE['X'], CRA=R_LD16),                                  # RA <- divisor
         dict(FTE=FTE['D'], CX=R_LD16),                                   # X  <- dividendo
         dict(FTE=FTE['RA'], CA=A_LDH, CB=A_LDL),                         # A:B <- divisor
         dict(CRA=R_CLR, UCNT=1)]                                         # residuo <- 0
    for k in (1, 2):
        p += [dict(FTE=FTE['X'], USEL=USEL['CERO_D'], UOP=UOP['ASL'], HAB=1, etq='IDIV_L%d' % k),
              dict(FTE=FTE['UPA_L'], CX=R_LDL),
              dict(FTE=FTE['X'], USEL=USEL['Q_DH'], UOP=UOP['ROL'], SELMUX=CIN_UPA, HAB=1),
              dict(FTE=FTE['UPA_H'], CX=R_LDH),
              dict(FTE=FTE['RA'], USEL=USEL['CERO_D'], UOP=UOP['ROL'], SELMUX=CIN_UPA, HAB=1),
              dict(FTE=FTE['UPA_L'], CRA=R_LDL),
              dict(FTE=FTE['RA'], USEL=USEL['Q_DH'], UOP=UOP['ROL'], SELMUX=CIN_UPA, HAB=1),
              dict(FTE=FTE['UPA_H'], CRA=R_LDH),
              # prueba: residuo - divisor
              dict(FTE=FTE['RA'], USEL=USEL['B_D'], UOP=UOP['SUB'], SELMUX=CIN_0, HAB=1, UQ=1),
              dict(FTE=FTE['RA'], USEL=USEL['A_DH'], UOP=UOP['SUB'], SELMUX=CIN_UPA, HAB=1),
              dict(FC=F_UPA),
              dict(INSTR=SALTO_COND, PRUEBA=P_C, VF=1, LIGA='IDIV_S%d' % k),
              dict(FTE=FTE['UPA_H'], CRA=R_LDH, CX=R_INC),        # cabe: residuo y bit 1
              dict(FTE=FTE['UPA_Q'], CRA=R_LDL),
              dict(UCNT=2, INSTR=SALTO_COND, PRUEBA=P_FC, VF=0, LIGA='IDIV_L%d' % k,
                   etq='IDIV_S%d' % k)]
    p += [dict(FTE=FTE['X'], FZ=F_Z16),
          dict(FTE=FTE['RA'], CA=A_LDH, CB=A_LDL, FV=F_0, FC=F_0)]
    return fin(p)


def mr_idiv_casos():
    """Rutinas auxiliares de IDIV: divisor 0 y divisor >= $8000 (cociente 0 o 1)."""
    cero = fin([dict(CX=R_CLR, etq='IDIV_0'),
                dict(CX=R_DEC, FZ=F_0, FV=F_0, FC=F_1)])
    grande = fin([dict(FTE=FTE['X'], USEL=USEL['D_B'], UOP=UOP['SUB'], SELMUX=CIN_0,
                       HAB=1, UQ=1, etq='IDIV_G'),
                  dict(FTE=FTE['X'], USEL=USEL['DH_A'], UOP=UOP['SUB'], SELMUX=CIN_UPA, HAB=1),
                  dict(FC=F_UPA),
                  dict(INSTR=SALTO_COND, PRUEBA=P_C, VF=1, LIGA='IDIV_G0'),
                  dict(FTE=FTE['UPA_L'], CA=A_LDL),
                  dict(FTE=FTE['UPA_Q'], CB=A_LDL, CX=R_CLR),
                  dict(CX=R_INC, FZ=F_0, FV=F_0, FC=F_0)])
    g0 = fin([dict(CX=R_CLR, FZ=F_1, FV=F_0, FC=F_0, etq='IDIV_G0')])
    return [('IDIV divisor 0', cero), ('IDIV divisor grande', grande), ('IDIV cociente 0', g0)]


RMW_TABLA = {'NEG': ('NEG', BANDERAS_NZVC), 'COM': ('COM', BANDERAS_NZVC),
             'LSR': ('LSR', BANDERAS_NZVC), 'ROR': ('ROR', BANDERAS_NZVC),
             'ASR': ('ASR', BANDERAS_NZVC), 'ASL': ('ASL', BANDERAS_NZVC),
             'ROL': ('ROL', BANDERAS_NZVC), 'DEC': ('DEC', BANDERAS_NZV),
             'INC': ('INC', BANDERAS_NZV), 'TST': ('PASS', BANDERAS_NZVC)}
BANDERAS_CLR = dict(FN=F_0, FZ=F_1, FV=F_0, FC=F_0)


def mr_rmw(e):
    op, dest = e['oper'], e['dest']
    if dest in ('A', 'B'):
        ctrl = ACC_CTRL[dest]
        if op == 'CLR':
            return fin([m({ctrl: A_LDL}, BANDERAS_CLR, FTE=FTE['CERO'])])
        uop, band = RMW_TABLA[op]
        calc = dict(USEL=USEL['D_A' if dest == 'A' else 'D_B'], UOP=UOP[uop],
                    SELMUX=CIN_CCR, HAB=1)
        res = dict(band)
        if op != 'TST':
            res.update(FTE=FTE['UPA_L'], **{ctrl: A_LDL})
        return fin([calc, res])
    pre = dir_efectiva(e['modo']) + [cbd('RA')]
    if op == 'CLR':
        return fin(pre + [escribir('CERO', **BANDERAS_CLR)])
    uop, band = RMW_TABLA[op]
    calc = leer(USEL=USEL['CERO_D'], UOP=UOP[uop], SELMUX=CIN_CCR, HAB=1)
    if op == 'TST':
        res = dict(band)
    else:
        res = escribir('UPA_L', **band)
    return fin(pre + [calc, res])


CONDICIONES = {'BHI': (P_CZ, 0), 'BLS': (P_CZ, 1), 'BCC': (P_C, 0), 'BCS': (P_C, 1),
               'BNE': (P_Z, 0), 'BEQ': (P_Z, 1), 'BVC': (P_V, 0), 'BVS': (P_V, 1),
               'BPL': (P_N, 0), 'BMI': (P_N, 1), 'BGE': (P_VN, 0), 'BLT': (P_VN, 1),
               'BGT': (P_ZVN, 0), 'BLE': (P_ZVN, 1)}


def mr_branch(e):
    mn = e['mn']
    if mn == 'BRA':
        # bra: Reg.Dir <- PC ; bra_t: RA <- desplazamiento (con signo), PC++ ;
        # RA <- RA + PC ; PC <- RA
        t = [m(leer(CRA=R_LD16, CPC=R_INC), etq='BR_T'),
             dict(FDIR=FDIR['PC'], CRA=R_SUMA),
             dict(FTE=FTE['RA'], CPC=R_LD16)]
        # leer() pone FTE=MEM; se sustituye por MEM_SX (extensión de signo)
        t[0]['FTE'] = FTE['MEM_SX']
        return fin([cbd('PC')] + t)
    if mn == 'BRN':
        return fin([dict(CPC=R_INC)])
    pr, vf = CONDICIONES[mn]
    return fin([m(cbd('PC'), INSTR=SALTO_COND, PRUEBA=pr, VF=vf, LIGA='BR_T'),
                dict(CPC=R_INC)])


def _push_pc():
    return push('PC', 0) + push('PC', 1)


def mr_bsr(e):
    p = [cbd('PC'), leer(CRA=R_LD16, CPC=R_INC), dict(FDIR=FDIR['PC'], CRA=R_SUMA)]
    p[1]['FTE'] = FTE['MEM_SX']
    return fin(p + _push_pc() + [dict(FTE=FTE['RA'], CPC=R_LD16)])


def mr_jmp(e):
    return fin(dir_efectiva(e['modo']) + [dict(FTE=FTE['RA'], CPC=R_LD16)])


def mr_jsr(e):
    return fin(dir_efectiva(e['modo']) + _push_pc() + [dict(FTE=FTE['RA'], CPC=R_LD16)])


def apila_todo():
    """Secuencia de apilado del 68HC11: PCL PCH IYL IYH IXL IXH A B CCR."""
    p = []
    for f, bd in (('PC', 0), ('PC', 1), ('Y', 0), ('Y', 1), ('X', 0), ('X', 1),
                  ('A', 0), ('B', 0), ('CCR', 0)):
        p += push(f, bd)
    return p


def mr_trampa(nvec, extra):
    """Atención a interrupción / SWI / opcode ilegal."""
    p = apila_todo() + [m(dict(FI=FI_1), extra)]
    p += [vec(nvec), leer(BD=1, CPC=R_LDH), vec(nvec + 1), leer(CPC=R_LDL)]
    return fin(p, revisa_int=False)


def mr_misc(e):
    mn = e['mn']
    T = {
        'NOP': [{}],
        'TAP': [dict(FTE=FTE['A'], FC=F_BUS, FV=F_BUS, FZ=F_BUS, FN=F_BUS,
                     FH=FH_BUS, FI=FI_BUS, FX=FI_BUS, FS=FI_BUS)],
        'TPA': [dict(FTE=FTE['CCR'], CA=A_LDL)],
        'INX': [dict(CX=R_INC), dict(FTE=FTE['X'], FZ=F_Z16)],
        'DEX': [dict(CX=R_DEC), dict(FTE=FTE['X'], FZ=F_Z16)],
        'INY': [dict(CY=R_INC), dict(FTE=FTE['Y'], FZ=F_Z16)],
        'DEY': [dict(CY=R_DEC), dict(FTE=FTE['Y'], FZ=F_Z16)],
        'CLV': [dict(FV=F_0)], 'SEV': [dict(FV=F_1)],
        'CLC': [dict(FC=F_0)], 'SEC': [dict(FC=F_1)],
        'CLI': [dict(FI=FI_0)], 'SEI': [dict(FI=FI_1)],
        'SBA': [dict(USEL=USEL['B_A'], UOP=UOP['SUB'], SELMUX=CIN_0, HAB=1),
                m(BANDERAS_NZVC, FTE=FTE['UPA_L'], CA=A_LDL)],
        'CBA': [dict(USEL=USEL['B_A'], UOP=UOP['SUB'], SELMUX=CIN_0, HAB=1),
                dict(BANDERAS_NZVC)],
        'ABA': [dict(USEL=USEL['B_A'], UOP=UOP['ADD'], SELMUX=CIN_0, HAB=1),
                m(BANDERAS_HNZVC, FTE=FTE['UPA_L'], CA=A_LDL)],
        'TAB': [m(BANDERAS_CARGA8, FTE=FTE['A'], CB=A_LDL)],
        'TBA': [m(BANDERAS_CARGA8, FTE=FTE['B'], CA=A_LDL)],
        'TSX': [dict(FTE=FTE['SP'], CX=R_LD16), dict(CX=R_INC)],
        'TSY': [dict(FTE=FTE['SP'], CY=R_LD16), dict(CY=R_INC)],
        'TXS': [dict(FTE=FTE['X'], CSP=R_LD16), dict(CSP=R_DEC)],
        'TYS': [dict(FTE=FTE['Y'], CSP=R_LD16), dict(CSP=R_DEC)],
        'INS': [dict(CSP=R_INC)], 'DES': [dict(CSP=R_DEC)],
        'PSHA': push('A'), 'PSHB': push('B'),
        'PSHX': push('X', 0) + push('X', 1), 'PSHY': push('Y', 0) + push('Y', 1),
        'PULA': pull([dict(CA=A_LDL)]), 'PULB': pull([dict(CB=A_LDL)]),
        'PULX': pull([dict(BD=1, CX=R_LDH), dict(CX=R_LDL)]),
        'PULY': pull([dict(BD=1, CY=R_LDH), dict(CY=R_LDL)]),
        'RTS': pull([dict(BD=1, CPC=R_LDH), dict(CPC=R_LDL)]),
        'ABX': [dict(FTE=FTE['B'], CRA=R_LD16), dict(FDIR=FDIR['X'], CRA=R_SUMA),
                dict(FTE=FTE['RA'], CX=R_LD16)],
        'ABY': [dict(FTE=FTE['B'], CRA=R_LD16), dict(FDIR=FDIR['Y'], CRA=R_SUMA),
                dict(FTE=FTE['RA'], CY=R_LD16)],
        'XGDX': [dict(FTE=FTE['X'], CRA=R_LD16), dict(FTE=FTE['D'], CX=R_LD16),
                 dict(FTE=FTE['RA'], CA=A_LDH, CB=A_LDL)],
        'XGDY': [dict(FTE=FTE['Y'], CRA=R_LD16), dict(FTE=FTE['D'], CY=R_LD16),
                 dict(FTE=FTE['RA'], CA=A_LDH, CB=A_LDL)],
        'RTI': pull([dict(FC=F_BUS, FV=F_BUS, FZ=F_BUS, FN=F_BUS, FH=FH_BUS,
                          FI=FI_BUS, FX=FI_BUS, FS=FI_BUS),
                     dict(CB=A_LDL), dict(CA=A_LDL),
                     dict(BD=1, CX=R_LDH), dict(CX=R_LDL),
                     dict(BD=1, CY=R_LDH), dict(CY=R_LDL),
                     dict(BD=1, CPC=R_LDH), dict(CPC=R_LDL)]),
        # MUL: algoritmo de suma y corrimiento del libro (sec. 5.4.2)
        'MUL': [dict(USEL=USEL['D_A'], UOP=UOP['PASS'], UQ=1),          # Q <- A
                dict(FTE=FTE['CERO'], USEL=USEL['CERO_D'], UOP=UOP['PASS'],
                     HAB=1, UCNT=1),                                     # Y <- 0, cont <- 0
                dict(INSTR=SALTO_COND, PRUEBA=P_QO, VF=0, LIGA='MUL_S', etq='MUL_L'),
                dict(USEL=USEL['B_Y'], UOP=UOP['ADD'], SELMUX=CIN_0, HAB=1),  # Y <- Y + B
                dict(UQ=2, UCNT=2, INSTR=SALTO_COND, PRUEBA=P_FC, VF=0,
                     LIGA='MUL_L', etq='MUL_S'),                         # C:Y:Q >> 1
                dict(FTE=FTE['UPA_L'], CA=A_LDL),                        # A <- Y
                dict(FTE=FTE['UPA_Q'], CB=A_LDL, FC=F_C_B7)],            # B <- Q
    }
    T['LSRD'] = [dict(USEL=USEL['D_A'], UOP=UOP['LSR'], HAB=1),
                 dict(FTE=FTE['UPA_L'], CA=A_LDL),
                 dict(USEL=USEL['D_B'], UOP=UOP['ROR'], SELMUX=CIN_UPA, HAB=1),
                 dict(FTE=FTE['UPA_L'], CB=A_LDL, FC=F_UPA),
                 dict(FTE=FTE['D'], FZ=F_Z16, FN=F_N15),
                 dict(FV=F_V_NC)]
    T['ASLD'] = [dict(USEL=USEL['D_B'], UOP=UOP['ASL'], HAB=1),
                 dict(FTE=FTE['UPA_L'], CB=A_LDL),
                 dict(USEL=USEL['D_A'], UOP=UOP['ROL'], SELMUX=CIN_UPA, HAB=1),
                 dict(FTE=FTE['UPA_L'], CA=A_LDL, FC=F_UPA),
                 dict(FTE=FTE['D'], FZ=F_Z16, FN=F_N15),
                 dict(FV=F_V_NC)]
    if mn == 'SWI':
        return mr_trampa(6, {})
    if mn == 'IDIV':
        return mr_idiv()
    return fin(T[mn])


GENERADORES = {'ALU8': mr_alu8, 'MEM16': mr_mem16, 'RMW': mr_rmw, 'ARIT16': mr_arit16,
               'BRANCH': mr_branch, 'BSR': mr_bsr, 'JMP': mr_jmp, 'JSR': mr_jsr,
               'MISC': mr_misc}


# ============================================================ colocación
class Microensamblador:
    def __init__(self):
        self.rom = {}
        self.origen = {}
        self.etq = {}
        self.huecos = []

    def _pon(self, dirn, w, nombre):
        if dirn in self.rom:
            raise ValueError('dirección %03X ocupada (%s / %s)' % (dirn, self.origen[dirn], nombre))
        w = dict(w)
        if 'etq' in w:
            e = w.pop('etq')
            if e in self.etq:
                raise ValueError('etiqueta repetida ' + e)
            self.etq[e] = dirn
        self.rom[dirn] = w
        self.origen[dirn] = nombre

    def _hueco(self):
        if not self.huecos:
            raise RuntimeError('sin espacio libre en la memoria de microprograma')
        return self.huecos.pop(0)

    def coloca(self, nombre, palabras, base=None, cap=16):
        if base is None:
            base, cap = self._hueco()
        pos, resto, i = base, cap, 0
        inicio = base
        while i < len(palabras):
            w = palabras[i]
            if resto == 1 and len(palabras) - i > 1:
                nb, ncap = self._hueco()
                if w.get('INSTR', 0) != CONTINUA or 'LIGA' in w:
                    # la palabra hace su propio salto: se pone un salto incondicional
                    # en este lugar y la palabra pasa al siguiente hueco
                    self._pon(pos, dict(INSTR=SALTO_COND, PRUEBA=P_QX, VF=0, LIGA=nb), nombre)
                    pos, resto = nb, ncap
                    continue
                w = m(w, INSTR=SALTO_COND, PRUEBA=P_QX, VF=0)
                w['LIGA'] = nb
                self._pon(pos, w, nombre)
                pos, resto, i = nb, ncap, i + 1
                continue
            self._pon(pos, w, nombre)
            pos, resto, i = pos + 1, resto - 1, i + 1
        return inicio

    def empaqueta(self, w):
        v = 0
        for k, val in w.items():
            if k == 'LIGA' and isinstance(val, str):
                val = self.etq[val]
            b, a = POS[k]
            if not (0 <= val < (1 << a)):
                raise ValueError('valor fuera de rango %s=%r' % (k, val))
            v |= val << b
        return v


def construye_completo():
    me = Microensamblador()
    p1 = {e['op']: e for e in ISA if e['pag'] == 1}
    p2 = {e['op']: e for e in ISA if e['pag'] == 2}
    libres = [op for op in range(256) if op not in p1 and op not in (0x00, 0x18)]
    mapa2 = {}
    for op in sorted(p2):
        mapa2[op] = libres.pop(0)
    me.huecos = [(0x004, 12)] + [(op * 16 + 1, 15) for op in libres]

    me.coloca('FETCH', [m(cbd('PC'), etq='FETCH'),
                        m(leer(CPC=R_INC), INSTR=TRANSFORMACION, etq='FETCH1')],
              base=0x002, cap=2)
    reset = [m(vec(0xE), FI=FI_1, FX=FI_1, FS=FI_1, UCI=3),
             leer(BD=1, CPC=R_LDH), vec(0xF), leer(CPC=R_LDL)]
    me.coloca('RESET', fin(reset, revisa_int=False), base=0x000, cap=2)
    for op, e in sorted(p1.items()):
        me.coloca('%s %s' % (e['mn'], e['modo']), GENERADORES[e['clase']](e), base=op * 16)
    me.coloca('PREFIJO 18', [m(cbd('PC'), PAG2=1),
                             m(leer(CPC=R_INC), INSTR=TRANSFORMACION)], base=0x180)
    for op, e in sorted(p2.items()):
        me.coloca('18 %s %s' % (e['mn'], e['modo']), GENERADORES[e['clase']](e),
                  base=mapa2[op] * 16)
    for nombre, pal in mr_idiv_casos():
        me.coloca(nombre, pal)
    av = {}
    av['XIRQ'] = me.coloca('INT XIRQ', mr_trampa(4, dict(FX=FI_1, UCI=2)))
    av['IRQ'] = me.coloca('INT IRQ', mr_trampa(2, dict(UCI=1)))
    me.etq['ILEGAL'] = me.coloca('ILEGAL', mr_trampa(8, {}))
    # palabra 0 de cada opcode ilegal -> salto a la trampa
    for op in libres:
        me._pon(op * 16, dict(INSTR=SALTO_COND, PRUEBA=P_QX, VF=0, LIGA='ILEGAL'),
                'opcode ilegal %02X' % op)
    # página 2 no implementada -> trampa (dirección de la palabra ILEGAL)
    mapa2_completo = [mapa2.get(op, None) for op in range(256)]
    mapa2_dir = [(x * 16 if x is not None else me.etq['ILEGAL']) for x in mapa2_completo]
    return me, mapa2_dir, av


# ============================================================ salida VHDL
def genera_vhdl(me, mapa2_dir, av, ruta):
    L = []
    a = L.append
    a('-- ' + '=' * 74)
    a('-- microprograma_pkg.vhd  --  GENERADO AUTOMATICAMENTE por herramientas/microcodigo.py')
    a('-- No editar a mano: modifique el microcodigo en Python y regenere.')
    a('-- Formato de la micropalabra, memoria de microprograma (4096 x %d),' % ANCHO_ROM)
    a('-- mapa de la pagina 2 (prefijo $18) y direcciones Av de interrupcion.')
    a('-- ' + '=' * 74)
    a('library ieee;')
    a('use ieee.std_logic_1164.all;')
    a('use ieee.numeric_std.all;')
    a('')
    a('package microprograma_pkg is')
    a('')
    a('  constant UW_ANCHO : integer := %d;' % ANCHO_ROM)
    a('  subtype t_uw is std_logic_vector(UW_ANCHO-1 downto 0);')
    a('  type t_rom_up is array (0 to 4095) of t_uw;')
    a('  type t_mapa2 is array (0 to 255) of std_logic_vector(11 downto 0);')
    a('')
    a('  -- posicion de los campos (bit menos significativo y ancho)')
    for n, (b, w) in POS.items():
        a('  constant %-10s : integer := %2d;  constant %-10s : integer := %d;'
          % ('C_%s_L' % n, b, 'C_%s_W' % n, w))
    a('')
    a('  -- direcciones de microprograma importantes')
    a('  constant UP_RESET   : std_logic_vector(11 downto 0) := x"000";')
    a('  constant UP_FETCH1  : std_logic_vector(11 downto 0) := x"%03X";' % me.etq['FETCH1'])
    a('  constant AV_IRQ     : std_logic_vector(11 downto 0) := x"%03X";' % av['IRQ'])
    a('  constant AV_XIRQ    : std_logic_vector(11 downto 0) := x"%03X";' % av['XIRQ'])
    a('')
    a('  -- codificacion de los campos (enteros, para usarse en sentencias case)')
    for n, v in FTE.items():
        a('  constant FTE_%-7s : integer := %d;' % (n, v))
    for n, v in FDIR.items():
        a('  constant FDIR_%-6s : integer := %d;' % (n, v))
    for n, v in UOP.items():
        a('  constant UOP_%-7s : integer := %d;' % (n, v))
    for n, v in USEL.items():
        a('  constant USEL_%-6s : integer := %d;' % (n, v))
    a('')
    a('  -- lineas de control decodificadas de la micropalabra')
    a('  type t_control is record')
    for n, (b, w) in POS.items():
        tipo = 'std_logic' if w == 1 else 'std_logic_vector(%d downto 0)' % (w - 1)
        a('    %-9s : %s;' % ('m_' + n.lower(), tipo))
    a('  end record;')
    a('')
    a('  function decodifica(uw : t_uw) return t_control;')
    a('')
    CONSTANTES_AQUI = len(L)
    a('end package;')
    a('')
    a('package body microprograma_pkg is')
    a('')
    a('  function decodifica(uw : t_uw) return t_control is')
    a('    variable c : t_control;')
    a('  begin')
    for n, (b, w) in POS.items():
        if w == 1:
            a('    c.%-8s := uw(%d);' % ('m_' + n.lower(), b))
        else:
            a('    c.%-8s := uw(%d downto %d);' % ('m_' + n.lower(), b + w - 1, b))
    a('    return c;')
    a('  end function;')
    a('')
    a('end package body;')
    C = []
    a = C.append
    a('  -- contenido de la memoria de microprograma')
    a('  constant MICROPROGRAMA : t_rom_up := (')
    nd = ANCHO_ROM // 4
    for d in sorted(me.rom):
        v = me.empaqueta(me.rom[d])
        a('    16#%03X# => x"%0*X",  -- %s' % (d, nd, v, me.origen[d]))
    a('    others  => (others => \'0\'));')
    a('')
    a('  constant MAPA_PAG2 : t_mapa2 := (')
    filas = []
    for op in range(256):
        filas.append('16#%02X# => x"%03X"' % (op, mapa2_dir[op]))
    for i in range(0, 256, 4):
        a('    ' + ', '.join(filas[i:i + 4]) + (',' if i < 252 else ');'))
    a('')
    L[CONSTANTES_AQUI:CONSTANTES_AQUI] = C
    with open(ruta, 'w') as f:
        f.write('\n'.join(L) + '\n')


def genera_listado(me, ruta):
    with open(ruta, 'w') as f:
        f.write('LISTADO DE LA MEMORIA DE MICROPROGRAMA (%d palabras usadas de 4096, %d bits)\n\n'
                % (len(me.rom), ANCHO_ROM))
        inv = {v: k for k, v in me.etq.items() if isinstance(v, int)}
        ant = None
        for d in sorted(me.rom):
            if me.origen[d] != ant:
                f.write('\n; ---- %s\n' % me.origen[d])
                ant = me.origen[d]
            w = me.rom[d]
            campos = ' '.join('%s=%s' % (k, (('%03X' % v) if isinstance(v, int) else v)
                                         if k == 'LIGA' else v)
                              for k, v in w.items() if v != 0 or k == 'LIGA')
            f.write('%03X %-8s %s\n' % (d, inv.get(d, ''), campos))


if __name__ == '__main__':
    me, mapa2_dir, av = construye_completo()
    aqui = os.path.dirname(os.path.abspath(__file__))
    raiz = os.path.dirname(aqui)
    os.makedirs(os.path.join(raiz, 'vhdl'), exist_ok=True)
    os.makedirs(os.path.join(raiz, 'doc'), exist_ok=True)
    genera_vhdl(me, mapa2_dir, av, os.path.join(raiz, 'vhdl', 'microprograma_pkg.vhd'))
    genera_listado(me, os.path.join(raiz, 'doc', 'microprograma.lst'))
    print('micropalabra de %d bits (%d en ROM); %d palabras usadas; Av IRQ=%03X XIRQ=%03X; FETCH1=%03X'
          % (ANCHO, ANCHO_ROM, len(me.rom), av['IRQ'], av['XIRQ'], me.etq['FETCH1']))
