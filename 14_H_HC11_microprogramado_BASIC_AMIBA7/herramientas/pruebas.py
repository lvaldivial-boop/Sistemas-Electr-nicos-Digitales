# -*- coding: utf-8 -*-
"""Pruebas del microprograma: compara la microarquitectura contra el emulador
de referencia del 68HC11 instrucción por instrucción.   python3 pruebas.py"""
import os
import random
from simulador import lockstep, MicroCPU, Memoria, carga, FETCH1
from isa import ISA

AQUI = os.path.dirname(os.path.abspath(__file__))
PROG = os.path.join(os.path.dirname(AQUI), 'programas')


def lee(n):
    return open(os.path.join(PROG, n), encoding='utf-8').read()


def prueba_libro():
    u, r, s, _ = lockstep(lee('ejemplo_libro1.asm'), 60)
    m = u.mem.m
    assert m[0x2D] == 0xB5 and m[0x2E] == 0xEA, (hex(m[0x2D]), hex(m[0x2E]))
    print('  ejemplo 1 del libro: [$2D]=%02X [$2E]=%02X  OK' % (m[0x2D], m[0x2E]))
    u, r, s, _ = lockstep(lee('ejemplo_libro2.asm'), 30)
    assert u.X == 0x0023, hex(u.X)
    print('  ejemplo 2 del libro: X=%04X (5*7)  OK' % u.X)


# --------------------------------------------------------------- aleatoria
DATOS = 0x200          # zona de datos $200-$2FF
NO_ALEATORIAS = {'LDS', 'TXS', 'TYS', 'RTS', 'RTI', 'SWI', 'PULA', 'PULB', 'PULX',
                 'PULY', 'JMP', 'JSR', 'BSR', 'STS', 'TSX', 'TSY'}


def instr_aleatoria(rnd):
    cand = [e for e in ISA if e['mn'] not in NO_ALEATORIAS and e['clase'] != 'BRANCH']
    e = rnd.choice(cand)
    mn, modo = e['mn'], e['modo']
    pre = []
    if modo == 'INH':
        op = ''
    elif modo == 'IMM8':
        op = '#$%02X' % rnd.choice([0, 0x7F, 0x80, 0xFF, 1, rnd.randrange(256)])
    elif modo == 'IMM16':
        op = '#$%04X' % rnd.choice([0, 0x8000, 0x7FFF, rnd.randrange(65536)])
    elif modo == 'DIR':
        op = '<$%02X' % rnd.randrange(0x80, 0xFE)
    elif modo == 'EXT':
        op = '$%04X' % (DATOS + rnd.randrange(0, 0xFE))
    elif modo == 'IDX':
        pre = ['        LDX   #$%04X' % (DATOS + rnd.randrange(0, 0x80))]
        op = '$%02X,X' % rnd.randrange(0, 0x7E)
    lin = pre + ['        %-5s %s' % (mn, op)]
    if mn in ('LDX', 'XGDX', 'ABX', 'INX', 'DEX'):
        pass
    return lin


def programa_aleatorio(rnd, n):
    L = ['        ORG   $0400', '        LDS   #$03C0',
         '        LDX   #$%04X' % DATOS, '        LDY   #$1234']
    # valores iniciales
    for r in ('A', 'B'):
        L.append('        LDA%s  #$%02X' % (r, rnd.randrange(256)))
    for _ in range(n):
        x = instr_aleatoria(rnd)
        if x:
            L += x
        # saltos condicionales hacia adelante sobre una instrucción de 1 byte
        if rnd.random() < 0.15:
            b = rnd.choice([e['mn'] for e in ISA if e['clase'] == 'BRANCH'])
            L.append('        %-5s *+3' % b)
            L.append('        INCA')
        if rnd.random() < 0.05:   # banderas aleatorias (I queda en 1)
            L += ['        LDAA  #$%02X' % (rnd.randrange(256) | 0x10), '        TAP']
        # PSH/PUL balanceados
        if rnd.random() < 0.05:
            a, b2 = rnd.choice([('PSHA', 'PULB'), ('PSHX', 'PULY'), ('PSHB', 'PULA'),
                                ('PSHY', 'PULX')])
            L += ['        ' + a, '        ' + b2]
    L += ['FIN     BRA   FIN', '        ORG   $FFFE', '        FDB   $0400']
    # datos iniciales aleatorios
    for i in range(0, 0x100, 16):
        L.insert(0, '')
    datos = ['        ORG   $0080'] + ['        FCB   ' + ','.join(
        '$%02X' % rnd.randrange(256) for _ in range(16)) for _ in range(8)]
    datos += ['        ORG   $%04X' % DATOS] + ['        FCB   ' + ','.join(
        '$%02X' % rnd.randrange(256) for _ in range(16)) for _ in range(16)]
    return '\n'.join(L[:-2] + datos + L[-2:])


def prueba_aleatoria(semillas=40, n=150):
    tot = 0
    for s in range(semillas):
        rnd = random.Random(s)
        txt = programa_aleatorio(rnd, n)
        cuenta = txt.count('\n')
        try:
            lockstep(txt, cuenta, tam=4096)  # cuenta >= instrucciones ejecutadas
        except AssertionError:
            open('/tmp/fallo.asm', 'w').write(txt)
            raise
        tot += cuenta
    print('  %d programas aleatorios (~%d instrucciones) sin diferencias  OK' % (semillas, tot))


# --------------------------------------------------------------- control de flujo
FLUJO = r'''
        ORG   $0000
        LDS   #$03C0
        CLRA
        STAA  CNT
        LDX   #$0010
LAZO    LDAA  CNT
        ADDA  #3
        STAA  CNT
        DEX
        BNE   LAZO          ; 16 vueltas -> CNT = 48
        JSR   SUBR
        BSR   SUBR2
        LDX   #TABLA
        JSR   0,X           ; salto indexado a subrutina
        JMP   SIGUE
        STAA  $0300         ; no se ejecuta
SIGUE   LDAA  #$80
        CMPA  #$7F
        BGT   MAL           ; con signo $80 < $7F
        BHI   BIEN1         ; sin signo $80 > $7F
MAL     LDAA  #$EE
        STAA  ERR
BIEN1   LDAB  #$05
        LDAA  #$FB
        MUL
        STD   PROD          ; $FB*$05 = $04E7
        LDD   #$1234
        XGDX
        STX   XG
        SWI
        LDAA  #$5A
        STAA  TRAS
        CLI
        LDAA  #$01
        TAP                 ; intenta poner X? (no debe poder)
        TPA
        STAA  CCR1
FIN     BRA   FIN
SUBR    INC   CNT
        RTS
SUBR2   INC   CNT
        RTS
TABLA   DEC   CNT
        RTS
RSWI    LDAA  #$77
        STAA  ENSWI
        TSX
        STX   SPSWI
        RTI
        ORG   $0280
CNT     RMB   1
ERR     RMB   1
PROD    RMB   2
XG      RMB   2
TRAS    RMB   1
ENSWI   RMB   1
SPSWI   RMB   2
CCR1    RMB   1
        ORG   $FFF6
        FDB   RSWI
        ORG   $FFFE
        FDB   $0000
'''


def prueba_flujo():
    u, r, s, _ = lockstep(FLUJO, 140)
    m = u.mem.m
    g = lambda n: m[s[n] % 1024]
    assert g('CNT') == 48 + 2 - 1 + 0, g('CNT')
    assert g('ERR') == 0
    assert (g('PROD') << 8 | m[s['PROD'] + 1]) == 0xFB * 5
    assert g('TRAS') == 0x5A and g('ENSWI') == 0x77
    print('  control de flujo (Bcc, JSR/BSR/RTS, JMP, MUL, SWI/RTI, TAP): CNT=%d OK' % g('CNT'))


# --------------------------------------------------------------- interrupciones
INTS = r'''
        ORG   $0000
        LDS   #$03EF
        CLR   CONT
        CLR   NIRQ
        CLR   NXIRQ
        LDAA  #$00
        TAP                 ; I=0, X=0
PRIN    INC   CONT
        LDAA  CONT
        LDAB  #$11
        BRA   PRIN
RIRQ    INC   NIRQ
        LDAA  #$AA          ; se destruye A: RTI debe restaurarlo
        RTI
RXIRQ   INC   NXIRQ
        LDAB  #$BB
        RTI
        ORG   $0300
CONT    RMB   1
NIRQ    RMB   1
NXIRQ   RMB   1
        ORG   $FFF2
        FDB   RIRQ
        FDB   RXIRQ
        ORG   $FFFE
        FDB   $0000
'''


def prueba_interrupciones():
    ev = {20: 'IRQ', 33: 'XIRQ', 50: 'IRQ', 51: 'XIRQ', 80: 'IRQ'}
    u, r, s, at = lockstep(INTS, 120, irq_en=ev)
    m = u.mem.m
    assert m[s['NIRQ'] % 1024] == 3 and m[s['NXIRQ'] % 1024] == 2, (
        m[s['NIRQ'] % 1024], m[s['NXIRQ'] % 1024])
    assert [t for _, t in at] == ['IRQ', 'XIRQ', 'IRQ', 'XIRQ', 'IRQ'], at
    print('  IRQ/XIRQ (XIRQ anidada dentro de IRQ, apilado completo, RTI): %s OK' % at)


# --------------------------------------------------------------- programa demo con E/S
class MemoriaES:
    """RAM de 1 KB en espejo + puertos en $10xx (igual que computadora.vhd)."""
    def __init__(self, img, sw):
        self.tam = len(img)
        self.m = list(img)
        self.sw = sw
        self.p = {0x00: 0, 0x04: 0, 0x05: 0}

    def lee(self, d):
        if (d >> 8) == 0x10:
            return self.sw if (d & 0xFF) == 0x03 else self.p.get(d & 0xFF, 0)
        return self.m[d % self.tam]

    def escribe(self, d, v):
        if (d >> 8) == 0x10:
            if (d & 0xFF) in self.p:
                self.p[d & 0xFF] = v & 0xFF
        else:
            self.m[d % self.tam] = v & 0xFF


def prueba_demo():
    import simulador as S
    txt = lee('demo_amiba.asm').replace('LDX   #$FFFF', 'LDX   #$0003')
    img, s = carga(txt)
    mu, mr = MemoriaES(img, 0x81), MemoriaES(img, 0x81)
    u, r = S.MicroCPU(mu), S.RefCPU(mr)
    while u.P != FETCH1:
        u.paso()
    for k in range(400):
        if k in (150, 300):
            u.irq()
        if k == 360:
            u.xirq()
        u.instruccion()
        r.paso()
        if u.visito_av:
            r.trampa(0xFFF4, True) if u.visito_av == 'XIRQ' else r.trampa(0xFFF2)
        assert u.estado() == r.estado() and mu.m == mr.m and mu.p == mr.p, k
        if k == 299:
            assert mu.p[0x00] == 0x81 and mu.p[0x05] == 1, mu.p
            assert mu.p[0x04] % 10 == 0 and mu.p[0x04] > 0, mu.p
    print('  demo Amiba (E/S, MUL, IRQ, XIRQ): LEDs=%02X DISPH=%02X DISPB=%02X OK'
          % (mu.p[0], mu.p[5], mu.p[4]))


# --------------------------------------------------------------- LCD 2x16
class MemoriaLCD(MemoriaES):
    """Agrega el periférico LCD ($1010/$1011) con bandera de ocupado y DDRAM."""
    def __init__(self, img, sw, ocupado=3):
        super().__init__(img, sw)
        self.ddram = [0x20] * 0x80
        self.cursor = 0
        self.oc = 0
        self.t_oc = ocupado
        self.escrituras_ocupado = 0

    def lee(self, d):
        if d == 0x1010:                          # sin efectos laterales
            return 0x80 if self.oc else 0x00
        return super().lee(d)

    def tic(self):                               # una instrucción de tiempo
        if self.oc:
            self.oc -= 1

    def escribe(self, d, v):
        if d in (0x1010, 0x1011):
            if self.oc:
                self.escrituras_ocupado += 1     # se perdería en el hardware
                return
            if d == 0x1010:
                if v == 0x01:
                    self.ddram = [0x20] * 0x80
                    self.cursor = 0
                elif v & 0x80:
                    self.cursor = v & 0x7F
            else:
                self.ddram[self.cursor] = v
                self.cursor = (self.cursor + 1) & 0x7F
            self.oc = self.t_oc
            return
        super().escribe(d, v)

    def lineas(self):
        return (''.join(map(chr, self.ddram[0:16])), ''.join(map(chr, self.ddram[0x40:0x50])))


def prueba_lcd():
    import simulador as S
    txt = lee('demo_lcd.asm').replace('LDX   #$FFFF', 'LDX   #$0002')
    img, s = carga(txt)
    mu, mr = MemoriaLCD(img, 0xA5), MemoriaLCD(img, 0xA5)
    u, r = S.MicroCPU(mu), S.RefCPU(mr)
    while u.P != FETCH1:
        u.paso()
    for k in range(3000):
        if k in (700, 1500):
            u.irq()
        u.instruccion()
        r.paso()
        if u.visito_av:
            r.trampa(0xFFF4, True) if u.visito_av == 'XIRQ' else r.trampa(0xFFF2)
        mu.tic()
        mr.tic()
        assert u.estado() == r.estado() and mu.m == mr.m, k
    l1, l2 = mu.lineas()
    assert mu.escrituras_ocupado == 0
    assert l1 == 'HC11 AMIBA 7 LCD', repr(l1)
    assert l2.startswith('SW=A5 C=') and l2.endswith(' I=02 '), repr(l2)
    print('  demo LCD: |%s| |%s|  OK' % (l1, l2))


# --------------------------------------------------------------- monitor por puerto serie
class MemoriaTerminal(MemoriaLCD):
    """Agrega la SCI ($102B-$102F): la "terminal" es una cola de entrada y una
    lista de salida (lo que mostraría PuTTY)."""
    def __init__(self, img, sw, entrada):
        super().__init__(img, sw, ocupado=2)
        self.ent = list(entrada)
        self.sal = []

    def lee(self, d):
        if d == 0x102E:
            return 0xC0 | (0x20 if self.ent else 0)
        if d == 0x102F:
            return self.ent[0] if self.ent else 0
        if 0x102B <= d <= 0x102D:
            return 0
        return super().lee(d)

    def acceso_lectura(self, d):
        if d == 0x102F and self.ent:
            self.ent.pop(0)

    def escribe(self, d, v):
        if d == 0x102F:
            self.sal.append(v & 0xFF)
            return
        if 0x102B <= d <= 0x102E:
            return
        super().escribe(d, v)

    def texto(self):
        return bytes(self.sal).decode('latin-1')


def prueba_monitor():
    import simulador as S
    img, s = carga(lee('monitor.asm'), 32768)
    s19 = open(os.path.join(PROG, 'ejemplo_usuario.s19')).read()
    entrada = ('h\r' 'M 0200\r' 'A5\r' '\r' '3c\r' '.\r'
               'M 0300\r' '39\r' '.\r'
               'D 0200\r' 'L\r' + s19 + 'G 0100\r' 'G 0300\r' 'Z\r'
               'D 02x\x7f00\r')
    mu = MemoriaTerminal(img, 0, entrada.encode())
    mr = MemoriaTerminal(img, 0, entrada.encode())
    u, r = S.MicroCPU(mu), S.RefCPU(mr)
    while u.P != FETCH1:
        u.paso()
    k = ocioso = 0
    while ocioso < 20000:
        u.instruccion()
        r.paso()
        mu.tic()
        mr.tic()
        assert u.estado() == r.estado() and mu.m == mr.m and mu.sal == mr.sal, k
        k += 1
        ocioso = ocioso + 1 if not mu.ent else 0
    t = mu.texto()
    esperado = ['Monitor HC11 - AMIBA 7', 'D [dir]  muestra memoria', '0200 00 A5\r\n',
                '0201 00 \r\n', '0202 00 3C\r\n', '0200: A5 00 3C 00', 'Pegue el archivo S19',
                'Carga OK', 'Hola desde el programa de usuario!',
                '00 01 02 03 04 05 06 07 08 09 0A 0B 0C 0D 0E 0F',
                'SWI PC=0135 A=5A B=10 X=1234', 'Fin del programa', '> Z\r\n?']
    for e in esperado:
        assert e in t, 'falta %r en la salida:\n%s' % (e, t)
    assert mu.m[0x200] == 0xA5 and mu.m[0x202] == 0x3C and mu.m[0x300] == 0x39
    assert mu.lineas()[0] == 'MONITOR HC11 SCI', mu.lineas()
    # el retroceso ($7F) borró la 'x': "D 0200" muestra de nuevo $0200
    assert t.count('0200: A5') == 2 and t.endswith('> '), t
    print('  monitor serie (H, M, D, L S19, G con RTS/SWI, retroceso, LCD): %d instrucciones OK' % k)
    return t


# --------------------------------------------------------------- instrucciones de 16 bits
def prueba_16bits(n=600, semilla=3):
    """IDIV, ADDD, SUBD, CPX, CPY, LSRD, ASLD con valores extremos y aleatorios."""
    rnd = random.Random(semilla)
    ext = [0x0000, 0x0001, 0x7FFF, 0x8000, 0x8001, 0xFFFF, 0x00FF, 0xFF00]
    val = lambda: rnd.choice(ext) if rnd.random() < 0.4 else rnd.randrange(65536)
    L = ['        ORG   $0400', '        LDS   #$03C0']
    for _ in range(n):
        k = rnd.randrange(7)
        if k == 0:
            L += ['        LDD   #$%04X' % val(), '        LDX   #$%04X' % val(), '        IDIV']
        elif k in (1, 2):
            mn = 'ADDD' if k == 1 else 'SUBD'
            L += ['        LDD   #$%04X' % val()]
            modo = rnd.choice(['#', 'E', 'X', '<'])
            if modo == '#':
                L += ['        %s  #$%04X' % (mn, val())]
            elif modo == 'E':
                L += ['        %s  $%04X' % (mn, 0x200 + rnd.randrange(0, 0xFE))]
            elif modo == '<':
                L += ['        %s  <$%02X' % (mn, rnd.randrange(0x80, 0xFE))]
            else:
                L += ['        LDX   #$0200', '        %s  $%02X,X' % (mn, rnd.randrange(0, 0xFE))]
        elif k == 3:
            L += ['        LDX   #$%04X' % val(), '        CPX   #$%04X' % val(),
                  '        LDX   #$%04X' % val(), '        CPX   $%04X' % (0x200 + rnd.randrange(0xFE))]
        elif k == 4:
            L += ['        LDY   #$%04X' % val(), '        CPY   #$%04X' % val(),
                  '        CPY   $%04X' % (0x200 + rnd.randrange(0xFE)),
                  '        CPY   <$%02X' % rnd.randrange(0x80, 0xFE)]
        else:
            L += ['        LDD   #$%04X' % val(), '        ' + ('LSRD' if k == 5 else 'ASLD')]
        if rnd.random() < 0.2:
            L += ['        TPA', '        STAA  $%04X' % (0x300 + rnd.randrange(0x80))]
    L += ['FIN     BRA   FIN', '        ORG   $0080']
    L += ['        FCB   ' + ','.join('$%02X' % rnd.randrange(256) for _ in range(16)) for _ in range(8)]
    L += ['        ORG   $0200']
    L += ['        FCB   ' + ','.join('$%02X' % rnd.choice([0, 0xFF, 0x80, 0x7F, rnd.randrange(256)])
                                     for _ in range(16)) for _ in range(16)]
    L += ['        ORG   $FFFE', '        FDB   $0400']
    txt = '\n'.join(L)
    try:
        lockstep(txt, txt.count('\n'), tam=32768)
    except AssertionError:
        open('/tmp/fallo16.asm', 'w').write(txt)
        raise
    print('  16 bits (IDIV, ADDD, SUBD, CPX, CPY, LSRD, ASLD): %d casos sin diferencias  OK' % n)


if __name__ == '__main__':
    print('Pruebas del microprograma:')
    prueba_libro()
    prueba_flujo()
    prueba_interrupciones()
    prueba_aleatoria()
    prueba_16bits()
    prueba_demo()
    prueba_lcd()
    prueba_monitor()
    print('TODAS LAS PRUEBAS PASARON')
