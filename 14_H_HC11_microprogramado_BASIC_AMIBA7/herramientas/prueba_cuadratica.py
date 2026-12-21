# -*- coding: utf-8 -*-
"""Verifica cuadratica.asm corriendo sobre el monitor (emulador de referencia y
microarquitectura) contra un modelo exacto en Python y contra punto flotante."""
import math, random, sys
import simulador as S
import pruebas as P
from ensamblador import ensambla

def modelo(a, b, c):
    def fmt(n, den, sa):
        neg = (n < 0) ^ sa
        q = (abs(n) + den // 2) // den
        return ('-' if neg and q else '') + '%d.%02d' % (q // 100, q % 100)
    L = []
    if a == 0:
        L.append('ECUACION LINEAL')
        if b != 0:
            L.append('X=' + fmt(-100 * c, abs(b), b < 0))
        elif c == 0:
            L.append('TODO X ES SOLUCION')
        else:
            L.append('SIN SOLUCION')
        return L
    d = b * b - 4 * a * c
    L.append('DISCRIMINANTE = %d' % d)
    s = math.isqrt(abs(d) * 10000)
    p, den, sa = -100 * b, abs(2 * a), a < 0
    if d < 0:
        re, im = fmt(p, den, sa), fmt(s, den, False)
        L += ['RAICES COMPLEJAS', 'X1=%s+%si' % (re, im), 'X2=%s-%si' % (re, im)]
    elif d == 0:
        L += ['RAIZ DOBLE', 'X1=X2=' + fmt(p, den, sa)]
    else:
        L += ['DOS RAICES REALES', 'X1=' + fmt(p + s, den, sa), 'X2=' + fmt(p - s, den, sa)]
    return L

def flotante_ok(a, b, c, lineas):
    """las raíces impresas difieren a lo más 0.011 de las verdaderas"""
    if a == 0:
        return True
    d = b * b - 4 * a * c
    vals = []
    for l in lineas:
        if l.startswith('X1=') or l.startswith('X2='):
            vals.append(l.split('=')[-1])
    if d >= 0:
        r = sorted([(-b + math.sqrt(d)) / (2 * a), (-b - math.sqrt(d)) / (2 * a)])
        imp = sorted(float(v) for v in vals) if d > 0 else [float(vals[0])] * 2
        return all(abs(x - y) <= 0.011 for x, y in zip(r, imp))
    re, im = -b / (2 * a), math.sqrt(-d) / abs(2 * a)
    v = vals[0].rstrip('i')
    k = v.rfind('+')
    return abs(float(v[:k]) - re) <= 0.011 and abs(float(v[k + 1:]) - im) <= 0.011

def corre(casos, micro=False, extra=''):
    img, _ = P.carga(P.lee('monitor.asm'), 32768)
    prog, _, _ = ensambla(P.lee('cuadratica.asm'))
    for d, v in prog.items():
        img[d % 32768] = v
    ent = 'G 0100\r' + extra
    for i, (a, b, c) in enumerate(casos):
        ent += '%d\r%d\r%d\r' % (a, b, c) + ('S' if i < len(casos) - 1 else 'N')
    m = P.MemoriaTerminal(img, 0, ent.encode())
    cpu = S.MicroCPU(m) if micro else S.RefCPU(m)
    if micro:
        while cpu.P != S.FETCH1:
            cpu.paso()
    n = 0
    while True:
        cpu.instruccion() if micro else cpu.paso()
        m.tic()
        n += 1
        if 'Fin del programa' in m.texto()[-40:]:
            break
        if n > 40_000_000:
            raise RuntimeError('no terminó')
    return m.texto(), n, m

if __name__ == '__main__':
    rnd = random.Random(7)
    casos = [(1, -3, 2), (1, 2, 1), (1, 0, 1), (2, 3, -5), (-1, 0, 4), (0, 2, -3), (0, 0, 0),
             (0, 0, 5), (127, 127, 127), (-127, 127, -127), (1, 127, -127), (3, 1, 0),
             (1, -2, 5), (-127, -127, 127), (5, 0, 0), (1, 1, 1)]
    casos += [(rnd.randint(-127, 127), rnd.randint(-127, 127), rnd.randint(-127, 127))
              for _ in range(250)]
    casos += [(0, rnd.randint(-127, 127), rnd.randint(-127, 127)) for _ in range(20)]
    texto, n, m = corre(casos, extra='5\x7f-130\r')  # retroceso y fuera de rango antes del primer A
    bloques = texto.split('A? ')
    ok = 0
    for (a, b, c), blq in zip(casos, bloques[-len(casos):]):
        lineas = [l.strip() for l in blq.replace('\r', '').split('\n')]
        for e in modelo(a, b, c):
            assert e in lineas, (a, b, c, e, lineas)
        assert flotante_ok(a, b, c, lineas), (a, b, c, lineas)
        ok += 1
    assert '?FUERA DE RANGO' in texto
    print('referencia: %d ecuaciones correctas (%d instrucciones)' % (ok, n))
    texto, n, m = corre([(2, 3, -5), (1, 2, 5)], micro=True)
    for e in modelo(2, 3, -5) + modelo(1, 2, 5):
        assert e in texto, (e, texto)
    print('microarquitectura: 2 ecuaciones correctas (%d instrucciones), LCD=%s' % (n, m.lineas()))
    print(texto[texto.index('SOLUCION'):])
