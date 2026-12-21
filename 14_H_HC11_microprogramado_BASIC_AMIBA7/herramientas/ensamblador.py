# -*- coding: utf-8 -*-
"""
Ensamblador sencillo para el subconjunto 68HC11 del procesador.

    python3 ensamblador.py programa.asm [otro.asm ...] [-o ../vhdl/programa_pkg.vhd] [--tam 32768]

Con varios archivos, cada uno se ensambla por separado y sus imágenes se
combinan en programa_pkg.vhd (p. ej. monitor.asm basic.asm).

Genera siempre programa.lst (listado), programa.hex (imagen de memoria) y
programa.s19 (registros S1/S9 de Motorola para cargarlo con el comando L del
monitor desde PuTTY).

Sintaxis (estilo Motorola):
    ETIQUETA  MNEM  operando   ; comentario
    * comentario de línea completa
  operandos:  #dato (inmediato)   dir (extendido)   <dir (directo)
              desp,X (indexado)   etiqueta (relativo en saltos Bcc/BSR)
  números:    $1F  %1010  31  'A'     expresiones con + y -
  directivas: ORG  EQU  FCB  FDB  FCC  RMB  END  INCLUDE archivo

La memoria del sistema es de TAM bytes y se repite (espejo) en todo el mapa
de 64 KB, así que los vectores $FFF2..$FFFF quedan en las últimas
localidades de la RAM ($7FF2..$7FFF con 32 KB).  Para la Amiba 2 (Spartan-6
XC6SLX9, menos BRAM) use --tam 4096.
"""
import re
import sys
import os
from isa import por_mnemonico, ALIAS

TABLA = por_mnemonico()


class ErrorAsm(Exception):
    pass


def _valor(tok, simbolos, pc, paso):
    tok = tok.strip()
    if tok == '*':
        return pc
    if tok.startswith('$'):
        return int(tok[1:], 16)
    if tok.startswith('%'):
        return int(tok[1:], 2)
    if tok.startswith("'") and len(tok) >= 2:
        return ord(tok[1])
    if re.fullmatch(r'\d+', tok):
        return int(tok)
    if tok.upper() in simbolos:
        return simbolos[tok.upper()]
    if paso == 1:
        return 0
    raise ErrorAsm('símbolo no definido: ' + tok)


def evalua(expr, simbolos, pc, paso):
    """Expresión con + y - ; acepta caracteres como '+' o '-'."""
    toks = re.findall(r"'.'|[^+\-]+|[+\-]", expr.strip())
    toks = [t for t in toks if t.strip()]
    if toks and toks[0] in '+-':
        toks = ['0'] + toks
    v = _valor(toks[0], simbolos, pc, paso)
    for i in range(1, len(toks) - 1, 2):
        x = _valor(toks[i + 1], simbolos, pc, paso)
        v = v + x if toks[i] == '+' else v - x
    return v


def quita_comentario(linea):
    """Corta en ';' que no esté dentro de "cadena", /cadena/ de FCC o 'c'."""
    i, n = 0, len(linea)
    fcc = re.search(r'\bFCC\b', linea, re.I)
    while i < n:
        ch = linea[i]
        if ch == "'" and i + 2 < n + 1 and i + 2 <= n - 1 and linea[i + 2] == "'":
            i += 3
            continue
        if ch == "'" and i + 1 < n:          # 'c sin cierre (estilo Motorola)
            i += 2
            continue
        if fcc and i > fcc.end() and ch in '"/':
            j = linea.find(ch, i + 1)
            if j < 0:
                break
            i = j + 1
            continue
        if ch == ';':
            return linea[:i].rstrip()
        i += 1
    return linea.rstrip()


def expande(texto, base='.'):
    """Directiva INCLUDE archivo (ruta relativa al archivo que la contiene)."""
    L = []
    for linea in texto.splitlines():
        t = linea.split(';')[0].split()
        if len(t) >= 2 and t[0].upper() == 'INCLUDE' and linea[:1].isspace():
            ruta = os.path.join(base, t[1].strip('"'))
            L += expande(open(ruta, encoding='utf-8').read(), os.path.dirname(ruta)).splitlines()
        else:
            L.append(linea)
    return '\n'.join(L)


def ensambla(texto, base='.'):
    texto = expande(texto, base)
    simbolos = {}
    for paso in (1, 2):
        pc = 0
        mem = {}
        listado = []
        for nlin, linea in enumerate(texto.splitlines(), 1):
            crudo = linea
            linea = quita_comentario(linea)
            if not linea.strip() or linea.lstrip().startswith('*'):
                listado.append((None, [], crudo))
                continue
            etq = None
            if not linea[0].isspace():
                tk = linea.split(None, 1)
                etq = tk[0].rstrip(':').upper()
                linea = tk[1] if len(tk) > 1 else ''
            tk = linea.split(None, 1)
            mn = tk[0].upper() if tk else ''
            opnd = tk[1].strip() if len(tk) > 1 else ''
            try:
                if mn == 'EQU':
                    simbolos[etq] = evalua(opnd, simbolos, pc, paso)
                    listado.append((None, [], crudo))
                    continue
                if etq:
                    if paso == 1 and etq in simbolos:
                        raise ErrorAsm('etiqueta repetida ' + etq)
                    simbolos[etq] = pc
                if mn == '':
                    listado.append((pc, [], crudo))
                    continue
                if mn == 'ORG':
                    pc = evalua(opnd, simbolos, pc, paso)
                    listado.append((pc, [], crudo))
                    continue
                if mn == 'END':
                    listado.append((pc, [], crudo))
                    break
                inicio = pc
                bs = []
                if mn == 'FCB':
                    bs = [evalua(x, simbolos, pc, paso) & 0xFF for x in opnd.split(',')]
                elif mn == 'FDB':
                    for x in opnd.split(','):
                        v = evalua(x, simbolos, pc, paso) & 0xFFFF
                        bs += [v >> 8, v & 0xFF]
                elif mn == 'FCC':                 # FCC "texto"  o  FCC /texto/
                    d = opnd[0]
                    fin = opnd.index(d, 1)
                    bs = [ord(ch) & 0xFF for ch in opnd[1:fin]]
                elif mn == 'RMB':
                    pc += evalua(opnd, simbolos, pc, paso)
                    listado.append((inicio, [], crudo))
                    continue
                else:
                    bs = codifica(ALIAS.get(mn, mn), opnd, simbolos, pc, paso)
                for b in bs:
                    mem[pc & 0xFFFF] = b
                    pc += 1
                listado.append((inicio, bs, crudo))
            except ErrorAsm as ex:
                raise ErrorAsm('línea %d: %s\n  %s' % (nlin, ex, crudo))
            except (ValueError, KeyError) as ex:
                raise ErrorAsm('línea %d: %s\n  %s' % (nlin, ex, crudo))
    return mem, simbolos, listado


def codifica(mn, opnd, simbolos, pc, paso):
    if mn not in TABLA:
        raise ErrorAsm('instrucción no soportada: ' + mn)
    modos = TABLA[mn]

    def opc(e):
        return ([0x18] if e['pag'] == 2 else []) + [e['op']]

    if opnd == '':
        if 'INH' not in modos:
            raise ErrorAsm(mn + ' requiere operando')
        return opc(modos['INH'])
    if 'REL' in modos:
        e = modos['REL']
        dest = evalua(opnd, simbolos, pc, paso)
        base = opc(e)
        desp = dest - (pc + len(base) + 1)
        if paso == 2 and not -128 <= desp <= 127:
            raise ErrorAsm('salto fuera de alcance (%d)' % desp)
        return base + [desp & 0xFF]
    if opnd.startswith('#'):
        v = evalua(opnd[1:], simbolos, pc, paso)
        if 'IMM8' in modos:
            return opc(modos['IMM8']) + [v & 0xFF]
        if 'IMM16' in modos:
            return opc(modos['IMM16']) + [(v >> 8) & 0xFF, v & 0xFF]
        raise ErrorAsm(mn + ' no tiene modo inmediato')
    if re.search(r',\s*[Xx]\s*$', opnd):
        if 'IDX' not in modos:
            raise ErrorAsm(mn + ' no tiene modo indexado')
        d = opnd.rsplit(',', 1)[0].strip()
        v = evalua(d, simbolos, pc, paso) if d else 0
        if paso == 2 and not 0 <= v <= 255:
            raise ErrorAsm('desplazamiento indexado fuera de 0..255')
        return opc(modos['IDX']) + [v & 0xFF]
    if opnd.startswith('<'):
        if 'DIR' not in modos:
            raise ErrorAsm(mn + ' no tiene modo directo')
        v = evalua(opnd[1:], simbolos, pc, paso)
        return opc(modos['DIR']) + [v & 0xFF]
    v = evalua(opnd, simbolos, pc, paso)
    if 'EXT' in modos:
        return opc(modos['EXT']) + [(v >> 8) & 0xFF, v & 0xFF]
    if 'DIR' in modos:
        return opc(modos['DIR']) + [v & 0xFF]
    raise ErrorAsm('modo no válido para ' + mn)


def imagen(mem, tam):
    img = [0] * tam
    for d, b in mem.items():
        img[d % tam] = b
    return img


def escribe_s19(mem, ruta, inicio=None):
    """Registros S1 de hasta 16 bytes con direcciones consecutivas, y S9."""
    L = []
    dirs = sorted(mem)
    i = 0
    while i < len(dirs):
        base = dirs[i]
        datos = [mem[base]]
        i += 1
        while i < len(dirs) and dirs[i] == base + len(datos) and len(datos) < 16:
            datos.append(mem[dirs[i]])
            i += 1
        reg = [len(datos) + 3, base >> 8, base & 0xFF] + datos
        L.append('S1' + ''.join('%02X' % b for b in reg) + '%02X' % (~sum(reg) & 0xFF))
    ini = inicio or 0
    reg = [3, ini >> 8, ini & 0xFF]
    L.append('S9' + ''.join('%02X' % b for b in reg) + '%02X' % (~sum(reg) & 0xFF))
    with open(ruta, 'w') as f:
        f.write('\r\n'.join(L) + '\r\n')


def escribe_vhdl(img, ruta, nombre):
    L = ['-- ' + '=' * 74,
         '-- programa_pkg.vhd -- GENERADO por herramientas/ensamblador.py a partir de',
         '--   ' + nombre,
         '-- Contenido inicial de la memoria externa (programa + vectores).',
         '-- ' + '=' * 74,
         'library ieee;', 'use ieee.std_logic_1164.all;', '',
         'package programa_pkg is',
         '  constant MEM_BITS_DIR : integer := %d;' % (len(img).bit_length() - 1),
         '  type t_mem is array (0 to %d) of std_logic_vector(7 downto 0);' % (len(img) - 1),
         '  constant PROGRAMA : t_mem := (']
    usados = [(i, b) for i, b in enumerate(img) if b != 0]
    for i, b in usados:
        L.append('    16#%03X# => x"%02X",' % (i, b))
    L.append("    others => x\"00\");")
    L.append('end package;')
    with open(ruta, 'w') as f:
        f.write('\n'.join(L) + '\n')


def main():
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return
    tam = 32768
    sal = None
    if '--tam' in args:
        i = args.index('--tam')
        tam = int(args[i + 1])
        del args[i:i + 2]
    if '-o' in args:
        i = args.index('-o')
        sal = args[i + 1]
        del args[i:i + 2]
    total = {}
    for ent in args:                      # varios archivos: se combinan las imágenes
        texto = open(ent, encoding='utf-8').read()
        mem, simb, lst = ensambla(texto, os.path.dirname(os.path.abspath(ent)))
        base = os.path.splitext(ent)[0]
        with open(base + '.lst', 'w', encoding='utf-8') as f:
            for d, bs, crudo in lst:
                hx = ' '.join('%02X' % b for b in bs)
                f.write('%s  %-12s %s\n' % ('%04X' % d if d is not None else '    ', hx, crudo))
        img = imagen(mem, tam)
        with open(base + '.hex', 'w') as f:
            for i in range(0, tam, 16):          # sólo renglones con datos
                if any(img[i:i + 16]):
                    f.write('%04X: %s\n' % (i, ' '.join('%02X' % b for b in img[i:i + 16])))
        escribe_s19(mem, base + '.s19', simb.get('INICIO'))
        for d, v in mem.items():
            k = d % tam
            if k in total and total[k] != v:
                raise SystemExit('error: %s se encima con otro archivo en $%04X' % (ent, d))
            total[k] = v
        print('ensamblado %s: %d bytes; %s.lst / .hex / .s19' % (ent, len(mem), base))
    if sal:
        escribe_vhdl(imagen(total, tam), sal, ' + '.join(os.path.basename(a) for a in args))
        print('memoria inicial ->', sal)


if __name__ == '__main__':
    main()
