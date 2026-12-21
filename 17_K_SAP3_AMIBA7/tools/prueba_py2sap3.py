#!/usr/bin/env python3
"""
Prueba del compilador py2sap3: cada programa se ejecuta en Python normal y en el
modelo SAP-3 (compilado), y se comparan el texto impreso, los valores de OUT 3 y
la memoria escrita con mem[].   python prueba_py2sap3.py
"""
import os, sys, glob, random
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import py2sap3 as P


def run_python(src, sw):
    out_txt = []; out3 = []; mem = bytearray(65536)

    class Mem:
        def __getitem__(self, a): return mem[a & 0xFFFF]
        def __setitem__(self, a, v): mem[a & 0xFFFF] = v & 0xFF

    class Halt(Exception): pass

    def p(*args, sep=' ', end='\n'):
        out_txt.append(sep.join(str(a) for a in args) + end)

    def halt(): raise Halt()
    env = dict(print=p, out=lambda x: out3.append(x & 0xFF), putc=lambda x: out_txt.append(chr(x & 0xFF)),
               sw=lambda: sw, mem=Mem(), halt=halt)
    try:
        exec(compile(src, '<prog>', 'exec'), env)
    except Halt:
        pass
    return ''.join(out_txt), out3, mem


def run_sap3(src, sw):
    asm = P.Compiler(src).compile()
    image, lines, lst, labels, end = asm.assemble(0x0800)
    mem = [0] * 65536
    P.R.assemble_lines(lines, mem)                      # como lo haria el monitor
    assert all(mem[k] == v for k, v in image.items())
    c, n, m = P.simulate(image, 0x0800, sw, 50_000_000)
    assert c.halt, 'no termino'
    txt = bytes(c.out4).decode('latin-1').replace('\r\n', '\n')
    return txt, c.out3, m, n, len(lines)


CASOS = {
'expresiones': '''
a = 1234
b = 56
print(a + b, a - b, a * 53, a // b, a % b)
print(a & b, a | b, a ^ b, a << 3, a >> 2, ~a & 255)
print(int(a > b), int(a < b), int(a == 1234), int(a != 1234), int(b <= 56), int(b >= 57))
print(int(1 < b < 100), int(1 < b < 50), int(not a), int(not 0), a and b, 0 or b, 0 and a, a or b, b and 0 and a)
print(60000 // 7, 60000 % 37, 40000 // 40001, 65535 // 65535, 50000 // 3, 65535 % 256)
print(65535 // 1, 0 // 5, 7 % 7, 255 * 257, 3 * 0)
x = 10
x += 5; x -= 3; x *= 4; x //= 3; x %= 7; x <<= 2; x >>= 1; x |= 256; x &= 0x1F0; x ^= 3
print(x)
y = -1 & 0xFFFF
print(y, -5 + 10)
''',
'funciones': '''
def cuadrado(n):
    return n * n
def suma3(a, b, c):
    return a + b + c
def nada():
    pass
def anidada(x):
    return suma3(cuadrado(x), cuadrado(x + 1), x)
def contador():
    global total
    total += 1
total = 0
for i in range(5):
    contador()
nada()
print(cuadrado(12), suma3(1, 2, 3), anidada(5), total)
print(suma3(cuadrado(2), suma3(1, 1, 1), 100 - cuadrado(3)))
''',
'ciclos': '''
s = 0
for i in range(0, 100, 7):
    s += i
print(s)
for i in range(20, 3, -4):
    print(i, end=",")
print()
i = 0
while True:
    i += 1
    if i % 3 == 0:
        continue
    if i > 20:
        break
    print(i, end=" ")
print()
n = 0
while n < 10 and not (n == 7):
    n += 1
print("n =", n)
for i in range(3):
    for j in range(3):
        if j == i:
            continue
        print(i, j, sep="-", end=" ")
print()
if n == 1:
    print("uno")
elif n == 7:
    print("siete")
else:
    print("otro")
''',
'memoria': '''
for i in range(256):
    mem[0x2000 + i] = (i * 7 + 3) & 255
i = 0xFF
while True:
    mem[0x3000 + i] = mem[0x2000 + i]
    if i == 0:
        break
    i -= 1
iguales = 0
for i in range(256):
    if mem[0x3000 + i] == mem[0x2000 + i]:
        iguales += 1
print("iguales:", iguales)
out(mem[0x30FF])
halt()
print("esto no se imprime")
''',
}


if __name__ == '__main__':
    progs = dict(CASOS)
    for f in sorted(glob.glob(os.path.join(HERE, 'ejemplos_python', '*.py'))):
        progs[os.path.basename(f)] = open(f, encoding='utf-8').read()
    # expresiones al azar comparadas con Python (sin pasar de 16 bits)
    random.seed(7)
    lines = []
    for k in range(120):
        a, b = random.randrange(65536), random.randrange(1, 65536)
        op = random.choice(['+', '-', '*', '//', '%', '&', '|', '^', '<', '>=', '==', '!=', 'and', 'or'])
        if op == '+' and a + b > 65535: b = 65535 - a
        if op == '-' and b > a: a, b = b, a
        if op == '*': a, b = a % 256, b % 256
        if op in ('<', '>=', '==', '!='):
            lines.append('a = %d\nb = %d\nprint(int(a %s b))' % (a, b, op))
        else:
            lines.append('a = %d\nb = %d\nprint(a %s b)' % (a, max(b, 1) if op in ('//', '%') else b, op))
    progs['aleatorio'] = '\n'.join(lines)
    ok = True
    for name, src in progs.items():
        for sw in ((0x00, 0x5A, 0xFF) if 'interruptores' in name else (0x5A,)):
            t1, o1, m1 = run_python(src, sw)
            t2, o2, m2, n, nl = run_sap3(src, sw)
            same = (t1 == t2 and o1 == o2 and all(m1[i] == m2[i] for i in range(0x2000, 0x4000)))
            if not same:
                ok = False
                print('DIFERENTE: %s (sw=%02X)\nPython:\n%s\nSAP-3:\n%s\n%s %s' % (name, sw, t1, t2, o1, o2))
                break
        else:
            print('%-18s igual a Python  (%4d lineas, %8d estados T)' % (name, nl, n), flush=True)
    # errores esperados
    for bad, msg in [('x = 1.5', 'no permitido'), ('print(f"{x}")', 'f-strings'), ('x = 70000', '16 bits'),
                     ('def f(n):\n    return f(n)\nf(1)', 'recursion'), ('import os', 'no permitida'),
                     ('y = z + 1', 'no tiene valor'), ('x = 3 / 2', '//'), ('l = [1, 2]', 'no permitida')]:
        try:
            P.Compiler(bad).compile(); print('NO detecto el error en:', bad); ok = False
        except P.CompileError as ex:
            assert msg in str(ex), (bad, str(ex))
    print('errores de compilacion detectados: OK')
    print('TODO OK' if ok else 'HAY DIFERENCIAS')
