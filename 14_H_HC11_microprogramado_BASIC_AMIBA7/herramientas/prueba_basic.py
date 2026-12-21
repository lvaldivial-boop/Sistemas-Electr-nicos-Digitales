# -*- coding: utf-8 -*-
"""Pruebas del intérprete BASIC: monitor + basic en la memoria, una terminal
simulada que va tecleando cuando el programa espera una tecla (INCH)."""
import os
import sys
import simulador as S
import pruebas as P
from ensamblador import ensambla, imagen

PROG = P.PROG


def sistema():
    total = {}
    simb_m = None
    for n in ('monitor.asm', 'basic.asm'):
        mem, simb, _ = ensambla(P.lee(n), PROG)
        if n == 'monitor.asm':
            simb_m = simb
        total.update(mem)
    return imagen(total, 32768), simb_m


IMG, SM = sistema()
INCH = SM['INCH']


def sesion(trozos, micro=False, limite=60_000_000, eco=False):
    """trozos: lista de textos; cada uno se entrega cuando la CPU espera tecla."""
    m = P.MemoriaTerminal(list(IMG), 0, b'')
    cpu = S.MicroCPU(m) if micro else S.RefCPU(m)
    if micro:
        while cpu.P != S.FETCH1:
            cpu.paso()
    pend = list(trozos)
    n = 0
    espera = 0
    desde = 0
    while n < limite:
        desde += 1
        if not m.ent and pend and pend[0].startswith('\x03') and desde > 100000:
            m.ent = list(pend.pop(0).encode('latin-1'))     # Ctrl-C con el programa corriendo
            desde = 0
        if not m.ent and cpu.PC == INCH:
            espera += 1
            if espera > 3:                 # sigue esperando: siguiente trozo
                if not pend:
                    break
                m.ent = list(pend.pop(0).encode('latin-1'))
                espera = 0
                desde = 0
        cpu.instruccion() if micro else cpu.paso()
        if n % 8 == 0:
            m.tic()
        n += 1
    return m.texto(), n


def limpia(t):
    """Aplica los retrocesos y quita CR."""
    s = []
    for ch in t:
        if ch == '\b':
            if s:
                s.pop()
        elif ch != '\r':
            s.append(ch)
    return ''.join(s)


def verifica(salida, esperados):
    for e in esperados:
        assert e in salida, 'falta %r en:\n%s' % (e, salida)


def prueba_directo():
    t, n = sesion(['B\r', 'PRINT 2+3*4\r', 'PRINT 10/4; -7/2; 1/3\r',
                   '? SQR(2), SQR(49), 2^10, 2^-2\r', 'PRINT INT(-2.5); INT(7.99); ABS(-3.25)\r',
                   'PRINT 5>3; 5<3; 2=2; 2<>2; 3<=3; 4>=5\r',
                   'A=1.5: B=A*A: PRINT "B=";B\r', 'PRINT (1+2)*(3+4)-10/(2+3)\r',
                   'PRINT 123456.78+0.22\r', 'PRINT 1/0\r', 'PRINT 2+\r', 'GOTO 100\r',
                   'X$="HOLA": PRINT X$;" MUNDO"\r', 'PRINT 1000000*1000000\r',
                   'Z9=-0.05: PRINT Z9*2\r'])
    s = limpia(t)
    verifica(s, ['HC11 BASIC', '\nOK', ' 14 \n', ' 2.5 -3.5  0.33 \n',
                 ' 1.41          7             1024          0.25 \n',
                 '-3  7  3.25 \n', ' 1  0  1  0  1  0 \n', 'B= 2.25 \n', ' 19 \n',
                 ' 123457 \n', '?DIVISION ENTRE CERO', '?ERROR DE SINTAXIS',
                 '?LINEA INEXISTENTE', 'HOLA MUNDO', '?DESBORDAMIENTO', '-0.1 '])
    print('  modo directo (aritmética, funciones, relaciones, cadenas, errores): %d instr OK' % n)


CUAD = open(os.path.join(PROG, 'cuadratica.bas')).read().replace('\n', '\r')


def prueba_cuadratica(micro=False):
    t, n = sesion(['B\r', 'NEW\r', CUAD, 'RUN\r', '2\r', '3\r', '-5\r', 's\r',
                   '1\r', '2\r', '5\r', 'S\r', '1\r', '-2\r', '1\r', 'S\r',
                   '0\r', '2\r', '-3\r', 'N\r', 'LIST 40\r', 'BYE\r'], micro=micro)
    s = limpia(t)
    verifica(s, ['SOLUCION DE A*X^2 + B*X + C = 0', 'A? 2', 'DISCRIMINANTE = 49 ',
                 'DOS RAICES REALES', 'X1= 1 \n', 'X2=-2.5 \n',
                 'DISCRIMINANTE =-16 ', 'RAICES COMPLEJAS', 'X1=-1 + 2 i', 'X2=-1 - 2 i',
                 'RAIZ DOBLE', 'X1=X2= 1 ', 'ECUACION LINEAL', 'X= 1.5 ',
                 'OTRA ECUACION (S/N)? N', '410 IF R$="S" THEN 50', 'Monitor HC11'])
    print('  cuadratica.bas (%s): %d instrucciones OK' % ('microarquitectura' if micro else 'referencia', n))
    return s


PROG2 = '\r'.join([
    '10 REM PRUEBAS DE CONTROL',
    '20 S=0',
    '30 FOR I=1 TO 10',
    '40 S=S+I',
    '50 NEXT I',
    '60 PRINT "SUMA=";S',
    '70 FOR J=10 TO 1 STEP -3: PRINT J;: NEXT',
    '80 PRINT',
    '90 GOSUB 200: GOSUB 200',
    '100 K=0',
    '110 K=K+1: IF K<5 THEN 110',
    '120 PRINT "K=";K',
    '130 INPUT "NOMBRE";N$',
    '140 PRINT "HOLA ";N$',
    '150 INPUT X,Y',
    '160 PRINT X;"*";Y;"=";X*Y',
    '170 FOR A1=1 TO 3: FOR B1=1 TO 2: PRINT A1*10+B1;: NEXT B1: NEXT A1: PRINT',
    '180 IF N$<>"ANA" THEN PRINT "NO ES ANA" : GOTO 190',
    '185 PRINT "ES ANA"',
    '190 END',
    '200 C=C+1: PRINT "SUBRUTINA";C: RETURN',
    '']) + '\r'


def prueba_control():
    t, n = sesion(['B\r', 'NEW\r', PROG2, 'RUN\r', 'pepe\r', 'abc\r', '2.5\r', '-4\r',
                   '25 REM\r', '25\r', '185 PRINT "ES ANA!"\r', 'LIST\r',
                   'RUN\r', 'ana\r', '3\r', '3\r'])
    s = limpia(t)
    verifica(s, ['SUMA= 55 \n', ' 10  7  4  1 \n', 'SUBRUTINA 1 \n', 'SUBRUTINA 2 \n',
                 'K= 5 \n', 'NOMBRE? PEPE', 'HOLA PEPE', '?REPITA', ' 2.5 *-4 =-10 \n',
                 ' 11  12  21  22  31  32 \n', 'NO ES ANA', '185 PRINT "ES ANA!"',
                 'HOLA ANA', 'ES ANA!', ' 3 * 3 = 9 '])
    assert '25 REM' not in s.split('\nLIST\n')[1].split('RUN')[0], 'la línea 25 debió borrarse'
    print('  FOR/NEXT, GOSUB, IF, INPUT, cadenas, edición de líneas, LIST: %d instr OK' % n)


def carga_bas(n):
    return open(os.path.join(PROG, n)).read().replace('\n', '\r')


def prueba_ejemplos():
    t, n = sesion(['B\r', 'NEW\r', carga_bas('primos.bas'), 'RUN\r', '30\r',
                   'NEW\r', carga_bas('tabla.bas'), 'RUN\r',
                   'NEW\r', '10 FOR I=1 TO 3\r20 FOR J=1 TO 5\r30 IF J=2 THEN 50\r'
                   '40 NEXT J\r50 PRINT I;J;\r60 NEXT I\r70 FOR K=1 TO 2: FOR K=5 TO 6: PRINT K;: NEXT K\r', 'RUN\r'])
    s = limpia(t)
    verifica(s, [' 2  3  5  7  11  13  17  19  23  29 \n',
                 ' 1  2  3  4  5  6  7  8  9 \n', ' 9  18  27  36  45  54  63  72  81 \n',
                 'PROMEDIO DE 1/1 A 1/5:\n 0.46 \n',
                 ' 1  2  2  2  3  2  5  6 \n'])
    print('  primos.bas, tabla.bas, salida de FOR con GOTO, FOR repetido: %d instr OK' % n)


def prueba_break():
    t, n = sesion(['B\r', 'NEW\r', '10 GOTO 10\r', 'RUN\r', '\x03', 'PRINT 7\r'])
    s = limpia(t)
    verifica(s, ['?INTERRUMPIDO EN 10', ' 7 '])
    print('  Ctrl-C interrumpe el programa: OK')


if __name__ == '__main__':
    print('Pruebas del intérprete BASIC:')
    prueba_directo()
    prueba_control()
    prueba_break()
    prueba_ejemplos()
    s = prueba_cuadratica()
    if '-v' in sys.argv:
        print(s)
    if '--micro' in sys.argv:
        prueba_cuadratica(micro=True)
    print('BASIC: TODAS LAS PRUEBAS PASARON')
