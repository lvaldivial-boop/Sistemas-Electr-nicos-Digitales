#!/usr/bin/env python3
"""
bas2sap3 - traductor de BASIC (estilo Tiny BASIC) al ensamblador del SAP-3 (8085)

    python bas2sap3.py programa.bas                 traduce y simula
    python bas2sap3.py programa.bas --puerto COM7   traduce, simula, carga y ejecuta
    python bas2sap3.py programa.bas --sw 5A         interruptores para la simulacion

Produce programa.asm (lineas para el monitor) y programa.lst (listado con cada
linea de BASIC y sus instrucciones). No hace falta saber Python: solo tenerlo
instalado para correr este programa.

BASIC QUE ACEPTA
  10 REM comentario                    ' tambien es comentario
  20 LET A = 5          (LET es opcional:  A = 5)
  30 PRINT "TEXTO"; A; " "; B          ; junta, , deja un espacio, ; al final no cambia de linea
  40 IF A > 3 THEN 100                 IF ... THEN linea   o   IF ... THEN instrucciones
  45 IF A = 0 THEN PRINT "CERO" ELSE PRINT "NO"
  50 GOTO 30
  60 FOR I = 1 TO 10 STEP 2   ...   NEXT I
  70 GOSUB 500    ...   500 ... RETURN
  80 OUT 3, A          LEDs y displays      OUT 4, 65  caracter a PuTTY
  90 POKE 8192, A      escribe memoria      A = PEEK(8192)  lee memoria
  95 S = INP(1)        lee los interruptores (tambien SW())
  96 INPUT "A = "; A   pide un numero en PuTTY (tambien INPUT A, B)
  99 END               (o STOP)
  Varias instrucciones en una linea se separan con :
  Operadores: + - * / MOD   = <> < <= > >=   AND OR NOT   ( )
  Numeros enteros de -32768 a 32767, como Tiny BASIC; hexadecimal con &H2000 o $2000
  (&HE000 y mayores sirven como direcciones de memoria).
  Variables: letras y digitos (A, B1, SUMA). Todas empiezan en 0.
  / es division entera (hacia cero) y MOD conserva el signo del dividendo.
  Funciones: SQR(x) raiz cuadrada entera, ABS(x), PEEK(dir), INP(1).
"""
import ast, os, re, sys, argparse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import py2sap3 as P
from py2sap3 import CompileError, Ref

KEYW = {'AND': 'and', 'OR': 'or', 'NOT': 'not', 'MOD': '%'}
FUNCS = {'PEEK', 'INP', 'SW', 'ABS', 'SQR'}


class BasicError(Exception):
    pass


# ============================================================================ lectura del programa
def split_top(s, seps):
    """divide s por los separadores que no esten entre comillas ni parentesis"""
    out, cur, q, depth = [], '', False, 0
    i = 0
    while i < len(s):
        c = s[i]
        if c == '"':
            q = not q
        elif not q and c == '(':
            depth += 1
        elif not q and c == ')':
            depth -= 1
        if not q and depth == 0 and c in seps:
            out.append((cur, c)); cur = ''
        else:
            cur += c
        i += 1
    out.append((cur, None))
    return out


def find_kw(s, kw):
    """posicion de la palabra kw fuera de comillas, o -1"""
    q = False
    for i in range(len(s)):
        if s[i] == '"': q = not q
        if not q and s[i:i + len(kw)].upper() == kw:
            before = s[i - 1] if i else ' '
            after = s[i + len(kw)] if i + len(kw) < len(s) else ' '
            if not (before.isalnum() or before == '_') and not (after.isalnum() or after == '_'):
                return i
    return -1


def to_python(expr, cond=False):
    """expresion de BASIC -> expresion de Python"""
    out = []; i = 0; s = expr.strip()
    if not s: raise BasicError('falta una expresion')
    while i < len(s):
        c = s[i]
        if c.isspace():
            i += 1; continue
        if c == '"':
            raise BasicError('los textos entre comillas solo pueden ir en PRINT')
        m = re.match(r'(&H|\$)([0-9A-Fa-f]+)', s[i:])
        if m:
            out.append('0x' + m.group(2)); i += len(m.group(0)); continue
        m = re.match(r'[0-9]+', s[i:])
        if m:
            out.append(str(int(m.group(0)))); i += len(m.group(0)); continue
        m = re.match(r'[A-Za-z][A-Za-z0-9_]*', s[i:])
        if m:
            w = m.group(0).upper(); i += len(m.group(0))
            if w in KEYW: out.append(' %s ' % KEYW[w])
            elif w in FUNCS: out.append('__' + w)
            elif w in ('THEN', 'ELSE', 'GOTO', 'TO', 'STEP', 'GOSUB'):
                raise BasicError('palabra %s fuera de lugar' % w)
            else: out.append('B_' + w)
            continue
        two = s[i:i + 2]
        if two in ('<>', '><'): out.append('!='); i += 2; continue
        if two in ('<=', '>=', '=<', '=>'):
            out.append({'=<': '<=', '=>': '>='}.get(two, two)); i += 2; continue
        if c == '=': out.append('=='); i += 1; continue
        if c == '/': out.append('//'); i += 1; continue
        if c in '+-*()<>,': out.append(c); i += 1; continue
        raise BasicError('caracter no valido en la expresion: %r' % c)
    py = ''.join(out)
    try:
        node = ast.parse(py, mode='eval').body
    except SyntaxError:
        raise BasicError('expresion mal escrita: %s' % expr.strip())
    for n in ast.walk(node):                                   # sin numeros de linea de Python
        for attr in ('lineno', 'end_lineno'):
            if hasattr(n, attr): setattr(n, attr, None)
    return node


def parse_program(text):
    """regresa [(numero, texto_original, [instrucciones])]"""
    lines = []; seen = set()
    for k, raw in enumerate(text.splitlines(), 1):
        s = raw.strip()
        if not s: continue
        m = re.match(r'([0-9]+)\s*(.*)$', s)
        if not m:
            raise BasicError('renglon %d: falta el numero de linea: %s' % (k, s))
        num = int(m.group(1)); body = m.group(2)
        if num in seen: raise BasicError('la linea %d esta repetida' % num)
        if lines and num < lines[-1][0]:
            raise BasicError('la linea %d esta fuera de orden' % num)
        seen.add(num)
        lines.append((num, s, body))
    return lines


# ============================================================================ traductor
class BasicCompiler(P.Compiler):
    def __init__(self, text):
        super().__init__('')
        self.text_src = text
        self.fors = []           # (variable, limite, paso, etiqueta inicio, etiqueta fin)
        self.signed = True       # como Tiny BASIC: enteros de -32768 a 32767
        self.targets = set()

    # nombres: todas las variables de BASIC son globales y empiezan en 0
    def var(self, name, node, store=False):
        if name.startswith('B_'):
            lab = 'V_' + name[2:]
            self.gvars[name] = lab
            return lab
        return super().var(name, node, store)

    def call(self, e, statement):
        a = self.a
        if isinstance(e.func, ast.Name) and e.func.id.startswith('__'):
            f = e.func.id[2:]
            if f == 'PEEK':
                if len(e.args) != 1: raise CompileError('PEEK lleva un argumento')
                self.expr(e.args[0]); a.ins('MOV', 'L', 'M'); a.ins('MVI', 'H', '00'); return
            if f in ('INP', 'SW'):
                port = 1
                if e.args:
                    port = self.const(e.args[0])
                    if port is None or port > 255: raise CompileError('INP lleva un puerto fijo: INP(1)')
                a.ins('IN', '%02X' % port); a.ins('MOV', 'L', 'A'); a.ins('MVI', 'H', '00'); return
            if len(e.args) != 1: raise CompileError('%s lleva un argumento' % f)
            if f == 'ABS':
                self.expr(e.args[0]); self.rt.add('neg')
                skip = self.new()
                a.ins('MOV', 'A', 'H'); a.ins('ORA', 'A'); a.ins('JP', Ref(skip))
                a.ins('CALL', Ref('R_NEG')); a.label(skip); return
            if f == 'SQR':
                self.expr(e.args[0]); self.rt.add('sqr'); a.ins('CALL', Ref('R_SQR')); return
        raise CompileError('funcion desconocida')

    def compile_basic(self):
        prog = parse_program(self.text_src)
        nums = {n for n, _, _ in prog}
        a = self.a
        a.note('programa en BASIC')
        a.ins('LXI', 'SP', 'E000')
        for num, src, body in prog:
            a.note(src)
            a.label('N%d' % num)
            try:
                self.statements(body, nums)
            except (BasicError, CompileError) as ex:
                raise BasicError('linea %d: %s' % (num, ex))
        if self.fors:
            raise BasicError('falta NEXT para el FOR %s' % self.fors[-1][0][2:])
        a.ins('HLT')
        bad = self.targets - nums
        if bad:
            raise BasicError('GOTO/GOSUB/THEN a una linea que no existe: %s' %
                             ', '.join(str(b) for b in sorted(bad)))
        self.runtime()
        a.note('variables')
        for lab in sorted(set(self.gvars.values())):
            a.label(lab); a.data([0, 0])
        if self.strings: a.note('textos')
        for lab, bs in self.strings:
            a.label(lab); a.data(bs)
        return a

    # ------------------------------------------------------------------ instrucciones de una linea
    def statements(self, body, nums):
        rest = body.strip()
        while rest:
            m = re.match(r'(?i)IF\b', rest)
            if m:                                   # IF consume el resto de la linea
                self.if_stmt(rest[2:], nums); return
            m = re.match(r"(?i)(REM\b|')", rest)
            if m: return
            parts = split_top(rest, ':')
            self.one(parts[0][0].strip(), nums)
            rest = ':'.join(p for p, _ in parts[1:]) if len(parts) > 1 else ''
            rest = rest.strip()

    def if_stmt(self, s, nums):
        a = self.a
        k = find_kw(s, 'THEN'); kg = find_kw(s, 'GOTO')
        if k < 0 and kg < 0: raise BasicError('IF sin THEN')
        if k < 0 or (0 <= kg < k):
            cond_txt, then_txt = s[:kg], 'GOTO ' + s[kg + 4:]
        else:
            cond_txt, then_txt = s[:k], s[k + 4:]
        node = to_python(cond_txt)
        ke = find_kw(then_txt, 'ELSE')
        else_txt = None
        if ke >= 0:
            then_txt, else_txt = then_txt[:ke], then_txt[ke + 4:]
        lf = self.new(); le = self.new()
        self.cond(node, lf, False)
        self.branch(then_txt, nums)
        if else_txt is not None:
            a.ins('JMP', Ref(le)); a.label(lf); self.branch(else_txt, nums); a.label(le)
        else:
            a.label(lf)

    def branch(self, txt, nums):
        t = txt.strip()
        if re.fullmatch(r'[0-9]+', t):              # THEN 100
            self.goto(int(t)); return
        self.statements(t, nums)

    def goto(self, n):
        self.targets.add(n); self.a.ins('JMP', Ref('N%d' % n))

    def one(self, s, nums):
        a = self.a
        if not s: return
        w = re.match(r'[A-Za-z]+', s)
        word = w.group(0).upper() if w else ''
        rest = s[len(word):] if w else s
        if word == 'LET':
            s = rest.strip(); w = re.match(r'[A-Za-z]+', s); word = ''
        if word in ('END', 'STOP') and not rest.strip():
            a.ins('HLT'); return
        if word == 'GOTO':
            self.goto(self.number(rest)); return
        if word == 'GOSUB':
            n = self.number(rest); self.targets.add(n); a.ins('CALL', Ref('N%d' % n)); return
        if word == 'RETURN' and not rest.strip():
            a.ins('RET'); return
        if word == 'PRINT' or s.startswith('?'):
            self.print_stmt(s[1:] if s.startswith('?') else rest); return
        if word == 'OUT':
            p = split_top(rest, ',')
            if len(p) != 2: raise BasicError('use OUT puerto, valor   (OUT 3, A)')
            port = self.const(to_python(p[0][0]))
            if port not in (3, 4): raise BasicError('OUT solo a los puertos 3 (LEDs) y 4 (PuTTY)')
            v = to_python(p[1][0]); c = self.const(v)
            if c is not None: a.ins('MVI', 'A', '%02X' % (c & 0xFF))
            else: self.expr(v); a.ins('MOV', 'A', 'L')
            a.ins('OUT', '%02X' % port); return
        if word == 'POKE':
            p = split_top(rest, ',')
            if len(p) != 2: raise BasicError('use POKE direccion, valor')
            self.expr(to_python(p[1][0])); a.ins('PUSH', 'H')
            self.expr(to_python(p[0][0])); a.ins('POP', 'D'); a.ins('MOV', 'M', 'E'); return
        if word == 'FOR':
            self.for_stmt(rest); return
        if word == 'NEXT':
            self.next_stmt(rest); return
        if word == 'INPUT':
            self.input_stmt(rest); return
        m = re.match(r'([A-Za-z][A-Za-z0-9_]*)\s*=(.*)$', s)
        if m:                                        # asignacion
            self.expr(to_python(m.group(2)))
            a.ins('SHLD', Ref(self.var('B_' + m.group(1).upper(), None)))
            return
        raise BasicError('instruccion desconocida: %s' % s)

    def input_stmt(self, rest):
        """INPUT A   INPUT A, B   INPUT "TEXTO"; A   (los datos se escriben en PuTTY)"""
        a = self.a
        rest = rest.strip(); prompt = None
        if rest.startswith('"'):
            k = rest.find('"', 1)
            if k < 0: raise BasicError('texto mal cerrado en INPUT')
            prompt = rest[1:k]; rest = rest[k + 1:].strip()
            if rest[:1] in (';', ','): rest = rest[1:]
        names = [x.strip().upper() for x in rest.split(',')]
        if not names or not all(re.fullmatch(r'[A-Z][A-Z0-9_]*', n) for n in names):
            raise BasicError('use INPUT A   o   INPUT "TEXTO"; A, B')
        for i, n in enumerate(names):
            self.text(prompt if (prompt is not None and i == 0) else '? ', None)
            self.input_num()
            a.ins('SHLD', Ref(self.var('B_' + n, None)))

    def number(self, s):
        s = s.strip()
        if not re.fullmatch(r'[0-9]+', s): raise BasicError('se esperaba un numero de linea: %s' % s)
        return int(s)

    def print_stmt(self, rest):
        a = self.a
        rest = rest.strip()
        items = split_top(rest, ';,') if rest else []
        newline = True
        for idx, (txt, sep) in enumerate(items):
            t = txt.strip()
            if t:
                if t.startswith('"'):
                    if not (t.endswith('"') and len(t) >= 2 and t.count('"') == 2):
                        raise BasicError('texto mal cerrado: %s' % t)
                    self.text(t[1:-1], None)
                else:
                    self.expr(to_python(t)); self.putnum()
            if sep == ',':
                self.text(' ', None)
            if sep is not None and idx == len(items) - 2 and not items[-1][0].strip():
                newline = False
        if newline:
            self.text('\n', None)

    def for_stmt(self, rest):
        m = re.match(r'\s*([A-Za-z][A-Za-z0-9_]*)\s*=(.*)$', rest)
        if not m: raise BasicError('use FOR I = inicio TO fin [STEP paso]')
        v = 'B_' + m.group(1).upper(); body = m.group(2)
        kt = find_kw(body, 'TO')
        if kt < 0: raise BasicError('FOR sin TO')
        start = body[:kt]; tail = body[kt + 2:]
        ks = find_kw(tail, 'STEP'); step = 1
        if ks >= 0:
            st = to_python(tail[ks + 4:]); tail = tail[:ks]
            step = self.const(st)
            if step is None or step == 0: raise BasicError('STEP debe ser un numero fijo distinto de 0')
            if step >= 0x8000: step -= 0x10000
        a = self.a
        self.expr(to_python(start)); a.ins('SHLD', Ref(self.var(v, None)))
        self.hidden += 1
        lim = '__fin%d' % self.hidden; self.gvars[lim] = 'V_' + lim
        self.expr(to_python(tail)); a.ins('SHLD', Ref('V_' + lim))
        lt = self.new(); lend = self.new()
        a.label(lt)
        self.fors.append((v, lim, step, lt, lend))

    def next_stmt(self, rest):
        if not self.fors: raise BasicError('NEXT sin FOR')
        v, lim, step, lt, lend = self.fors.pop()
        name = rest.strip().upper()
        if name and 'B_' + name != v:
            raise BasicError('NEXT %s no corresponde al FOR %s' % (name, v[2:]))
        a = self.a
        N = lambda n: ast.Name(id=n, ctx=ast.Load())
        k = abs(step)
        if step > 0:      # termina si v >= lim  o  lim - v < paso   (sin pasar de 65535)
            done = ast.BoolOp(op=ast.Or(), values=[
                ast.Compare(left=N(v), ops=[ast.GtE()], comparators=[N(lim)]),
                ast.Compare(left=ast.BinOp(left=N(lim), op=ast.Sub(), right=N(v)), ops=[ast.Lt()],
                            comparators=[ast.Constant(value=k)])])
            nxt = ast.BinOp(left=N(v), op=ast.Add(), right=ast.Constant(value=k))
        else:             # termina si v <= lim  o  v - lim < |paso|  (sin bajar de 0)
            done = ast.BoolOp(op=ast.Or(), values=[
                ast.Compare(left=N(v), ops=[ast.LtE()], comparators=[N(lim)]),
                ast.Compare(left=ast.BinOp(left=N(v), op=ast.Sub(), right=N(lim)), ops=[ast.Lt()],
                            comparators=[ast.Constant(value=k)])])
            nxt = ast.BinOp(left=N(v), op=ast.Sub(), right=ast.Constant(value=k))
        done.values[1]._unsigned = True           # la diferencia se compara sin signo
        self.cond(done, lend, True)
        self.expr(nxt); a.ins('SHLD', Ref(self.var(v, None)))
        a.ins('JMP', Ref(lt))
        a.label(lend)


def main():
    P.fix_argv()
    ap = argparse.ArgumentParser(description='Traduce BASIC al ensamblador del SAP-3 (8085)')
    ap.add_argument('programa')
    ap.add_argument('--sw', default='00', help='interruptores para la simulacion (hex)')
    ap.add_argument('--puerto', help='COMx de la AMIBA 7 para cargar y ejecutar (requiere pyserial)')
    ap.add_argument('--tiempo', type=float, default=None, help='segundos a esperar la ejecucion en la tarjeta (por omision, lo que dura la simulacion + 20 s)')
    ap.add_argument('--max', type=int, default=20_000_000, help='estados T maximos en la simulacion')
    ap.add_argument('--entrada', help='datos para INPUT en la simulacion, separados por comas: 2,-4,-6')
    args = ap.parse_args()
    org = 0x0800
    text = open(args.programa, encoding='utf-8', errors='replace').read()
    try:
        comp = BasicCompiler(text); asm = comp.compile_basic()
        image, lines, lst, labels, end = asm.assemble(org)
    except (BasicError, CompileError) as ex:
        print('ERROR en', args.programa + ':', ex); sys.exit(1)
    base = os.path.splitext(args.programa)[0]
    open(base + '.asm', 'w').write('\n'.join(lines) + '\n')
    open(base + '.lst', 'w').write('\n'.join(lst) + '\n')
    mem = [0] * 65536
    P.R.assemble_lines(lines, mem)
    assert all(mem[k] == v for k, v in image.items())
    print('%s: %d lineas, %04XH-%04XH (%d bytes)  ->  %s.asm  %s.lst' %
          (args.programa, len(lines), org, end - 1, end - org, base, base))
    c, n, _ = P.simulate(image, org, int(args.sw, 16), args.max, P.keys_of(args.entrada))
    P.report(c, n)
    if args.puerto:
        P.send(lines, args.puerto, org, args.tiempo if args.tiempo else n / 10000 * 1.3 + 20,
               interactive='input' in comp.rt)


if __name__ == '__main__':
    main()
