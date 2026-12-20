#!/usr/bin/env python3
"""
py2sap3 - compilador de un subconjunto de Python al ensamblador del SAP-3 (8085)

Genera el programa en el formato que acepta el monitor del SAP-3 en la AMIBA 7
(una instruccion por linea, con su direccion de 4 digitos), lo simula con el
modelo de referencia sap3ref.py y, si se indica un puerto, lo carga en la
tarjeta y lo ejecuta.

    python py2sap3.py programa.py                 compila y simula
    python py2sap3.py programa.py --puerto COM7   compila, simula, carga y ejecuta
    python py2sap3.py programa.py --sw 5A         valor de los interruptores (IN 01)

Archivos que produce (junto al programa):
    programa.asm   lineas para el monitor (se pueden pegar en PuTTY poco a poco
                   o enviar con --puerto)
    programa.lst   listado con direcciones, bytes, etiquetas y lineas de Python

LO QUE ACEPTA (Python reducido)
  * Numeros enteros sin signo de 16 bits (0 a 65535); las operaciones dan la vuelta
    al pasar de 65535, como en el 8085. True = 1, False = 0.
  * Operadores  + - * // %   & | ^ ~   << >> (con un numero fijo)
                == != < <= > >=   and or not   -x
  * Instrucciones  x = expr   a, b = b, a + b   x += expr (y -= *= //= %= &= |= ^= <<= >>=)
                   if / elif / else   while   for i in range(...)   break
                   continue   pass   def f(a, b): ... return expr   global
  * Funciones propias de la tarjeta:
        out(x)        manda x (byte bajo) al puerto 3: LEDs y displays
        putc(x)       manda el caracter x a PuTTY (puerto 4)
        print(...)    textos entre comillas y numeros en decimal (sep= y end= fijos)
        sw()          lee los interruptores (puerto 1)
        mem[a]        lee o escribe el byte de la direccion a
        halt()        detiene la computadora
        int(x)        no cambia nada (las comparaciones ya valen 1 o 0)
    Las comparaciones valen 1 o 0: print(3 > 2) escribe 1 (Python escribe True).
  * No hay listas, cadenas en variables, numeros negativos ni con punto decimal,
    clases, import ni recursion (una funcion no puede llamarse a si misma).

Las variables y las funciones usan memoria fija (sin recursion). La pila esta en
E000H y el programa empieza en 0800H.
"""
import ast, os, sys, time, argparse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import sap3ref as R


class CompileError(Exception):
    def __init__(self, msg, node=None):
        line = getattr(node, 'lineno', None)
        super().__init__(('linea %d: ' % line if line else '') + msg)


class Ref:
    """referencia a una etiqueta (se resuelve al ensamblar)"""
    def __init__(self, name): self.name = name


# ============================================================================ ensamblador con etiquetas
class Asm:
    def __init__(self):
        self.items = []

    def ins(self, mn, *ops):
        self.items.append(('I', mn, list(ops)))

    def label(self, name):
        self.items.append(('L', name))

    def data(self, bs):
        self.items.append(('D', list(bs)))

    def note(self, text):
        self.items.append(('C', text))

    @staticmethod
    def _ops(ops, labels):
        out = []
        for o in ops:
            if isinstance(o, Ref):
                out.append('%04X' % labels[o.name] if labels is not None else '0000')
            else:
                out.append(o)
        return out

    def assemble(self, org):
        # primera pasada: direcciones
        labels = {}; addr = org
        for it in self.items:
            if it[0] == 'L':
                if it[1] in labels: raise CompileError('etiqueta repetida ' + it[1])
                labels[it[1]] = addr
            elif it[0] == 'I':
                bs = R.match(it[1], self._ops(it[2], None))
                if bs is None: raise CompileError('instruccion invalida %s %s' % (it[1], it[2]))
                addr += len(bs)
            elif it[0] == 'D':
                addr += len(it[1])
        if addr > 0xDF00:
            raise CompileError('el programa es demasiado grande (llega a %04XH)' % addr)
        # segunda pasada: bytes, lineas del monitor y listado
        image = {}; lines = []; lst = []; addr = org; pend = []
        for it in self.items:
            if it[0] == 'L':
                pend.append(it[1] + ':')
            elif it[0] == 'C':
                lst.append('                         ; ' + it[1])
            elif it[0] == 'I':
                ops = self._ops(it[2], labels)
                bs = R.match(it[1], ops)
                for i, b in enumerate(bs): image[addr + i] = b
                txt = it[1] + (' ' + ','.join(ops) if ops else '')
                lines.append('%04X %s' % (addr, txt))
                lab = ' '.join(pend); pend = []
                lst.append('%04X  %-9s %-14s %s' % (addr, ' '.join('%02X' % b for b in bs), lab, txt))
                addr += len(bs)
            else:
                bs = it[1]
                lab = ' '.join(pend); pend = []
                for k in range(0, len(bs), 7):
                    chunk = bs[k:k + 7]
                    for i, b in enumerate(chunk): image[addr + i] = b
                    lines.append('%04X %s' % (addr, ' '.join('%02X' % b for b in chunk)))
                    lst.append('%04X  %-24s %-14s datos' % (addr, ' '.join('%02X' % b for b in chunk),
                                                              lab if k == 0 else ''))
                    addr += len(chunk)
        return image, lines, lst, labels, addr


# ============================================================================ compilador
BUILTINS = {'out', 'putc', 'print', 'sw', 'halt', 'range', 'int', 'input'}


class Func:
    def __init__(self, node):
        self.node = node; self.name = node.name
        self.params = [a.arg for a in node.args.args]
        self.globals = set(); self.locals = set(self.params)
        self.label = 'F_' + node.name
        for n in ast.walk(node):
            if isinstance(n, ast.Global): self.globals.update(n.names)
        for n in ast.walk(node):
            if isinstance(n, (ast.Assign, ast.AugAssign, ast.For)):
                tg = n.targets if isinstance(n, ast.Assign) else [n.target]
                for t in tg:
                    for u in (t.elts if isinstance(t, ast.Tuple) else [t]):
                        if isinstance(u, ast.Name) and u.id not in self.globals:
                            self.locals.add(u.id)
        self.calls = {n.func.id for n in ast.walk(node)
                      if isinstance(n, ast.Call) and isinstance(n.func, ast.Name)}


class Compiler:
    def __init__(self, src):
        self.src = src.splitlines()
        self.a = Asm(); self.n = 0
        self.gvars = {}            # nombre -> etiqueta
        self.funcs = {}
        self.cur = None            # funcion actual
        self.loops = []
        self.strings = []          # (etiqueta, bytes)
        self.rt = set()            # rutinas de apoyo usadas
        self.hidden = 0
        self.signed = False        # True: enteros con signo de -32768 a 32767 (BASIC)

    # ------------------------------------------------------------------ utilidades
    def new(self, p='L'):
        self.n += 1
        return '%s%d' % (p, self.n)

    def var(self, name, node, store=False):
        if name.startswith('__') or name in ('mem',) or name in BUILTINS:
            raise CompileError('el nombre %r esta reservado' % name, node)
        if self.cur and name in self.cur.locals:
            return 'V_%s_%s' % (self.cur.name, name)
        if name in self.gvars:
            return self.gvars[name]
        raise CompileError('la variable %r no tiene valor asignado' % name, node)

    def const(self, node):
        if isinstance(node, ast.Constant) and type(node.value) in (int, bool):
            v = int(node.value)
            if not 0 <= v <= 0xFFFF:
                raise CompileError('el numero %d no cabe en 16 bits' % v, node)
            return v
        if (isinstance(node, ast.UnaryOp) and isinstance(node.op, ast.USub)
                and isinstance(node.operand, ast.Constant) and type(node.operand.value) is int):
            return (-node.operand.value) & 0xFFFF
        return None

    def string(self, s, node):
        try:
            bs = list(s.encode('latin-1'))
        except UnicodeEncodeError:
            raise CompileError('el texto tiene caracteres que no son ASCII/latin-1', node)
        bs = [b for c in bs for b in ([0x0D, 0x0A] if c == 0x0A else [c])]
        lab = self.new('S')
        self.strings.append((lab, bs + [0]))
        return lab

    # ------------------------------------------------------------------ programa
    def compile(self):
        tree = ast.parse('\n'.join(self.src))
        main = []
        for st in tree.body:
            if isinstance(st, ast.FunctionDef):
                if st.args.vararg or st.args.kwarg or st.args.kwonlyargs or st.args.defaults or st.decorator_list:
                    raise CompileError('la funcion %s solo puede tener parametros simples' % st.name, st)
                if st.name in self.funcs or st.name in BUILTINS:
                    raise CompileError('nombre de funcion repetido o reservado: ' + st.name, st)
                self.funcs[st.name] = Func(st)
            else:
                main.append(st)
        # variables globales: las que se asignan fuera de funciones o con global
        for st in main:
            for n in ast.walk(st):
                if isinstance(n, (ast.Assign, ast.AugAssign, ast.For)):
                    tg = n.targets if isinstance(n, ast.Assign) else [n.target]
                    for t in tg:
                        for u in (t.elts if isinstance(t, ast.Tuple) else [t]):
                            if isinstance(u, ast.Name): self.gvars.setdefault(u.id, 'V_' + u.id)
        for f in self.funcs.values():
            for g in f.globals: self.gvars.setdefault(g, 'V_' + g)
            for n in ast.walk(f.node):
                if isinstance(n, ast.FunctionDef) and n is not f.node:
                    raise CompileError('no se permiten funciones dentro de funciones', n)
        self.check_recursion()
        a = self.a
        a.note('programa principal')
        a.ins('LXI', 'SP', 'E000')
        for st in main: self.stmt(st)
        a.ins('HLT')
        for f in self.funcs.values():
            self.cur = f
            a.note('funcion %s(%s)' % (f.name, ', '.join(f.params)))
            a.label(f.label)
            for st in f.node.body: self.stmt(st)
            a.ins('LXI', 'H', '0000'); a.ins('RET')
            self.cur = None
        self.runtime()
        a.note('variables')
        names = sorted(set(self.gvars.values()) |
                       {'V_%s_%s' % (f.name, v) for f in self.funcs.values() for v in f.locals})
        for lab in names:
            a.label(lab); a.data([0, 0])
        if self.strings: a.note('textos')
        for lab, bs in self.strings:
            a.label(lab); a.data(bs)
        return a

    def check_recursion(self):
        state = {}
        def dfs(f, path):
            state[f] = 1
            for g in self.funcs[f].calls:
                if g in self.funcs:
                    if state.get(g) == 1:
                        raise CompileError('no se permite recursion: ' + ' -> '.join(path + [g]),
                                           self.funcs[g].node)
                    if g not in state: dfs(g, path + [g])
            state[f] = 2
        for f in self.funcs:
            if f not in state: dfs(f, [f])

    # ------------------------------------------------------------------ instrucciones
    def stmt(self, st):
        a = self.a
        if hasattr(st, 'lineno') and not isinstance(st, ast.FunctionDef):
            a.note('%d: %s' % (st.lineno, self.src[st.lineno - 1].strip()))
        if isinstance(st, ast.Assign):
            if len(st.targets) != 1:
                raise CompileError('solo una asignacion por linea (a = b = c no se permite)', st)
            t = st.targets[0]
            if isinstance(t, ast.Tuple):                           # a, b = b, a + b
                if not (isinstance(st.value, ast.Tuple) and len(st.value.elts) == len(t.elts)):
                    raise CompileError('a, b = ... necesita el mismo numero de valores a la derecha', st)
                for v in st.value.elts:
                    self.expr(v); a.ins('PUSH', 'H')
                for tt in reversed(t.elts):
                    if not isinstance(tt, ast.Name):
                        raise CompileError('a, b = ... solo con variables', st)
                    a.ins('POP', 'H'); a.ins('SHLD', Ref(self.var(tt.id, st)))
            else:
                self.assign(t, st.value, st)
        elif isinstance(st, ast.AugAssign):
            t = st.target
            if not isinstance(t, ast.Name):
                raise CompileError('+= solo con variables', st)
            self.assign(t, ast.BinOp(left=ast.Name(id=t.id, ctx=ast.Load()), op=st.op, right=st.value,
                                     lineno=st.lineno, col_offset=0), st)
        elif isinstance(st, ast.If):
            le = self.new(); lend = self.new()
            self.cond(st.test, le, False)
            for s in st.body: self.stmt(s)
            if st.orelse:
                a.ins('JMP', Ref(lend)); a.label(le)
                for s in st.orelse: self.stmt(s)
                a.label(lend)
            else:
                a.label(le)
        elif isinstance(st, ast.While):
            if st.orelse: raise CompileError('while ... else no se permite', st)
            lt = self.new(); lend = self.new()
            a.label(lt)
            self.cond(st.test, lend, False)
            self.loops.append((lt, lend))
            for s in st.body: self.stmt(s)
            self.loops.pop()
            a.ins('JMP', Ref(lt)); a.label(lend)
        elif isinstance(st, ast.For):
            self.for_range(st)
        elif isinstance(st, ast.Break):
            if not self.loops: raise CompileError('break fuera de un ciclo', st)
            a.ins('JMP', Ref(self.loops[-1][1]))
        elif isinstance(st, ast.Continue):
            if not self.loops: raise CompileError('continue fuera de un ciclo', st)
            a.ins('JMP', Ref(self.loops[-1][0]))
        elif isinstance(st, ast.Pass):
            pass
        elif isinstance(st, ast.Global):
            if not self.cur: raise CompileError('global solo dentro de una funcion', st)
        elif isinstance(st, ast.Return):
            if not self.cur: raise CompileError('return fuera de una funcion', st)
            if st.value is None: a.ins('LXI', 'H', '0000')
            else: self.expr(st.value)
            a.ins('RET')
        elif isinstance(st, ast.Expr):
            v = st.value
            if isinstance(v, ast.Constant) and isinstance(v.value, str):
                return                                            # comentario de documentacion
            if not isinstance(v, ast.Call):
                raise CompileError('esta linea no hace nada', st)
            self.call(v, statement=True)
        else:
            raise CompileError('instruccion de Python no permitida: %s' % type(st).__name__, st)

    def assign(self, t, value, st):
        a = self.a
        if isinstance(t, ast.Name):
            self.expr(value)
            a.ins('SHLD', Ref(self.var(t.id, st, store=True)))
        elif isinstance(t, ast.Subscript) and isinstance(t.value, ast.Name) and t.value.id == 'mem':
            self.expr(value); a.ins('PUSH', 'H')
            self.expr(t.slice); a.ins('POP', 'D'); a.ins('MOV', 'M', 'E')
        else:
            raise CompileError('solo se puede asignar a una variable o a mem[...]', st)

    def for_range(self, st):
        a = self.a
        it = st.iter
        if not (isinstance(st.target, ast.Name) and isinstance(it, ast.Call)
                and isinstance(it.func, ast.Name) and it.func.id == 'range' and 1 <= len(it.args) <= 3):
            raise CompileError('for solo con "for i in range(...)"', st)
        if st.orelse: raise CompileError('for ... else no se permite', st)
        args = it.args
        start = args[0] if len(args) > 1 else ast.Constant(value=0)
        stop = args[1] if len(args) > 1 else args[0]
        step = 1
        if len(args) == 3:
            step = self.const(args[2])
            if step is None or step == 0:
                raise CompileError('el paso de range debe ser un numero fijo distinto de 0', st)
            if step >= 0x8000: step -= 0x10000
        i = st.target.id
        self.hidden += 1
        hv = '__fin%d' % self.hidden
        self.gvars[hv] = 'V_' + hv
        mk = lambda n: ast.Name(id=n, ctx=ast.Load(), lineno=st.lineno)
        self.assign(ast.Name(id=i, ctx=ast.Store()), start, st)
        self.expr(stop); a.ins('SHLD', Ref('V_' + hv))
        lt = self.new(); lc = self.new(); lend = self.new()
        a.label(lt)
        cmp = ast.Compare(left=mk(i), ops=[ast.Lt() if step > 0 else ast.Gt()], comparators=[mk(hv)])
        self.cond(cmp, lend, False)
        self.loops.append((lc, lend))
        for s in st.body: self.stmt(s)
        self.loops.pop()
        a.label(lc)
        op = ast.Add() if step > 0 else ast.Sub()
        self.assign(ast.Name(id=i, ctx=ast.Store()),
                    ast.BinOp(left=mk(i), op=op, right=ast.Constant(value=abs(step))), st)
        a.ins('JMP', Ref(lt)); a.label(lend)

    def var_load(self, name, node):
        if name.startswith('__fin'):
            return self.gvars[name]
        return self.var(name, node)

    # ------------------------------------------------------------------ expresiones (resultado en HL)
    def expr(self, e):
        a = self.a
        c = self.const(e)
        if c is not None:
            a.ins('LXI', 'H', '%04X' % c); return
        if isinstance(e, ast.Name):
            a.ins('LHLD', Ref(self.var_load(e.id, e))); return
        if isinstance(e, ast.BinOp):
            return self.binop(e)
        if isinstance(e, ast.UnaryOp):
            if isinstance(e.op, ast.UAdd): return self.expr(e.operand)
            if isinstance(e.op, (ast.USub, ast.Invert)):
                self.expr(e.operand)
                a.ins('MOV', 'A', 'L'); a.ins('CMA'); a.ins('MOV', 'L', 'A')
                a.ins('MOV', 'A', 'H'); a.ins('CMA'); a.ins('MOV', 'H', 'A')
                if isinstance(e.op, ast.USub): a.ins('INX', 'H')
                return
        if isinstance(e, ast.BoolOp):                  # como en Python: regresa el ultimo valor evaluado
            le = self.new()
            for v in e.values[:-1]:
                self.expr(v); a.ins('MOV', 'A', 'H'); a.ins('ORA', 'L')
                a.ins('JZ' if isinstance(e.op, ast.And) else 'JNZ', Ref(le))
            self.expr(e.values[-1]); a.label(le)
            return
        if isinstance(e, ast.Compare) or (isinstance(e, ast.UnaryOp) and isinstance(e.op, ast.Not)):
            lf = self.new(); le = self.new()
            self.cond(e, lf, False)
            a.ins('LXI', 'H', '0001'); a.ins('JMP', Ref(le))
            a.label(lf); a.ins('LXI', 'H', '0000'); a.label(le)
            return
        if isinstance(e, ast.Call):
            return self.call(e, statement=False)
        if isinstance(e, ast.Subscript) and isinstance(e.value, ast.Name) and e.value.id == 'mem':
            self.expr(e.slice); a.ins('MOV', 'L', 'M'); a.ins('MVI', 'H', '00'); return
        if isinstance(e, ast.Constant):
            raise CompileError('valor no permitido: %r (solo enteros de 0 a 65535)' % (e.value,), e)
        if isinstance(e, ast.BinOp) and isinstance(e.op, ast.Div):
            pass
        raise CompileError('expresion no permitida: %s' % type(e).__name__, e)

    def pair(self, l, r):
        """HL = l, DE = r"""
        a = self.a
        c = self.const(r)
        self.expr(l)
        if c is not None:
            a.ins('LXI', 'D', '%04X' % c)
        elif isinstance(r, ast.Name):
            a.ins('XCHG'); a.ins('LHLD', Ref(self.var_load(r.id, r))); a.ins('XCHG')
        else:
            a.ins('PUSH', 'H'); self.expr(r); a.ins('XCHG'); a.ins('POP', 'H')

    def sub16(self):
        a = self.a
        a.ins('MOV', 'A', 'L'); a.ins('SUB', 'E'); a.ins('MOV', 'L', 'A')
        a.ins('MOV', 'A', 'H'); a.ins('SBB', 'D'); a.ins('MOV', 'H', 'A')

    def binop(self, e):
        a = self.a; op = e.op
        if isinstance(op, ast.Div):
            raise CompileError('use // para dividir (no hay numeros con punto decimal)', e)
        if isinstance(op, (ast.LShift, ast.RShift)):
            n = self.const(e.right)
            if n is None or n > 15:
                raise CompileError('<< y >> solo con un numero fijo de 0 a 15', e)
            self.expr(e.left)
            for _ in range(n):
                if isinstance(op, ast.LShift):
                    a.ins('DAD', 'H')
                else:
                    a.ins('ORA', 'A')                                   # CY = 0
                    a.ins('MOV', 'A', 'H'); a.ins('RAR'); a.ins('MOV', 'H', 'A')
                    a.ins('MOV', 'A', 'L'); a.ins('RAR'); a.ins('MOV', 'L', 'A')
            return
        c = self.const(e.right)
        if isinstance(op, (ast.Add, ast.Sub)) and c is not None and c <= 3:
            self.expr(e.left)
            for _ in range(c): a.ins('INX' if isinstance(op, ast.Add) else 'DCX', 'H')
            return
        self.pair(e.left, e.right)
        if isinstance(op, ast.Add):
            a.ins('DAD', 'D')
        elif isinstance(op, ast.Sub):
            self.sub16()
        elif isinstance(op, (ast.BitAnd, ast.BitOr, ast.BitXor)):
            mn = {ast.BitAnd: 'ANA', ast.BitOr: 'ORA', ast.BitXor: 'XRA'}[type(op)]
            a.ins('MOV', 'A', 'L'); a.ins(mn, 'E'); a.ins('MOV', 'L', 'A')
            a.ins('MOV', 'A', 'H'); a.ins(mn, 'D'); a.ins('MOV', 'H', 'A')
        elif isinstance(op, ast.Mult):
            self.rt.add('mul'); a.ins('CALL', Ref('R_MUL'))
        elif isinstance(op, (ast.FloorDiv, ast.Mod)) and self.signed:
            self.rt.update(('div', 'sdiv', 'neg')); a.ins('CALL', Ref('R_SDIV'))
            if isinstance(op, ast.Mod): a.ins('XCHG')
        elif isinstance(op, (ast.FloorDiv, ast.Mod)):
            self.rt.add('div'); a.ins('CALL', Ref('R_DIV'))
            if isinstance(op, ast.Mod): a.ins('XCHG')
        else:
            raise CompileError('operador no permitido: %s' % type(op).__name__, e)

    # ------------------------------------------------------------------ condiciones
    def cond(self, e, label, jump_if):
        """salta a label cuando el valor de verdad de e es jump_if"""
        a = self.a
        c = self.const(e)
        if c is not None:
            if bool(c) == jump_if: a.ins('JMP', Ref(label))
            return
        if isinstance(e, ast.UnaryOp) and isinstance(e.op, ast.Not):
            return self.cond(e.operand, label, not jump_if)
        if isinstance(e, ast.BoolOp):
            is_and = isinstance(e.op, ast.And)
            if is_and != jump_if:                 # and/falso  u  or/verdadero
                for v in e.values: self.cond(v, label, jump_if)
            else:
                skip = self.new()
                for v in e.values[:-1]: self.cond(v, skip, not jump_if)
                self.cond(e.values[-1], label, jump_if)
                a.label(skip)
            return
        if isinstance(e, ast.Compare):
            if len(e.ops) > 1:                    # a < b < c  ->  a < b and b < c
                parts = []; left = e.left
                for op, r in zip(e.ops, e.comparators):
                    parts.append(ast.Compare(left=left, ops=[op], comparators=[r], lineno=e.lineno))
                    left = r
                return self.cond(ast.BoolOp(op=ast.And(), values=parts), label, jump_if)
            op = e.ops[0]; l = e.left; r = e.comparators[0]
            if isinstance(op, (ast.Gt, ast.LtE)):
                l, r = r, l
                op = ast.Lt() if isinstance(op, ast.Gt) else ast.GtE()
            if isinstance(op, (ast.Is, ast.IsNot, ast.In, ast.NotIn)):
                raise CompileError('solo se permiten == != < <= > >=', e)
            self.pair(l, r)
            if self.signed and isinstance(op, (ast.Lt, ast.GtE)) and not getattr(e, '_unsigned', False):
                # con signo: invertir el bit 15 de los dos y comparar sin signo
                a.ins('MOV', 'A', 'H'); a.ins('XRI', '80'); a.ins('MOV', 'H', 'A')
                a.ins('MOV', 'A', 'D'); a.ins('XRI', '80'); a.ins('MOV', 'D', 'A')
            self.sub16()
            if isinstance(op, (ast.Eq, ast.NotEq)):
                a.ins('MOV', 'A', 'H'); a.ins('ORA', 'L')        # Z = 1 si son iguales
                eq = isinstance(op, ast.Eq)
                a.ins('JZ' if eq == jump_if else 'JNZ', Ref(label))
            else:                                               # CY = 1 si l < r
                lt = isinstance(op, ast.Lt)
                a.ins('JC' if lt == jump_if else 'JNC', Ref(label))
            return
        self.expr(e)
        a.ins('MOV', 'A', 'H'); a.ins('ORA', 'L')
        a.ins('JNZ' if jump_if else 'JZ', Ref(label))

    # ------------------------------------------------------------------ llamadas
    def call(self, e, statement):
        a = self.a
        if not isinstance(e.func, ast.Name):
            raise CompileError('solo se pueden llamar funciones por su nombre', e)
        name = e.func.id
        if name == 'print':
            if not statement: raise CompileError('print no regresa un valor', e)
            sep, end = ' ', '\n'
            for k in e.keywords:
                if k.arg not in ('sep', 'end') or not (isinstance(k.value, ast.Constant) and isinstance(k.value.value, str)):
                    raise CompileError('print solo acepta sep="..." y end="..." con texto fijo', e)
                if k.arg == 'sep': sep = k.value.value
                else: end = k.value.value
            for i, arg in enumerate(e.args):
                if i: self.text(sep, e)
                if isinstance(arg, ast.Constant) and isinstance(arg.value, str):
                    self.text(arg.value, e)
                elif isinstance(arg, ast.JoinedStr):
                    raise CompileError('no hay f-strings; separe el texto y los numeros con comas', e)
                else:
                    self.expr(arg); self.putnum()
            self.text(end, e)
            return
        if e.keywords: raise CompileError('no se permiten argumentos con nombre en %s()' % name, e)
        if name in ('out', 'putc'):
            if not statement: raise CompileError('%s no regresa un valor' % name, e)
            if len(e.args) != 1: raise CompileError('%s lleva un argumento' % name, e)
            c = self.const(e.args[0])
            if c is not None: a.ins('MVI', 'A', '%02X' % (c & 0xFF))
            else: self.expr(e.args[0]); a.ins('MOV', 'A', 'L')
            a.ins('OUT', '03' if name == 'out' else '04')
            return
        if name == 'sw':
            if e.args: raise CompileError('sw() no lleva argumentos', e)
            a.ins('IN', '01'); a.ins('MOV', 'L', 'A'); a.ins('MVI', 'H', '00')
            return
        if name == 'input':
            if statement: raise CompileError('use  x = int(input("texto"))', e)
            if len(e.args) > 1: raise CompileError('input lleva a lo mas un texto', e)
            if e.args:
                p = e.args[0]
                if not (isinstance(p, ast.Constant) and isinstance(p.value, str)):
                    raise CompileError('input solo acepta un texto fijo', e)
                self.text(p.value, e)
            self.input_num(); return
        if name == 'int':
            if len(e.args) != 1: raise CompileError('int() lleva un argumento', e)
            self.expr(e.args[0]); return
        if name == 'halt':
            a.ins('HLT'); return
        if name in self.funcs:
            f = self.funcs[name]
            if len(e.args) != len(f.params):
                raise CompileError('%s() lleva %d argumentos' % (name, len(f.params)), e)
            for arg in e.args:
                self.expr(arg); a.ins('PUSH', 'H')
            for p in reversed(f.params):
                a.ins('POP', 'H'); a.ins('SHLD', Ref('V_%s_%s' % (f.name, p)))
            a.ins('CALL', Ref(f.label))
            return
        raise CompileError('funcion desconocida: %s()' % name, e)

    def input_num(self):
        self.rt.update(('input', 'div', 'neg')); self.a.ins('CALL', Ref('R_INPUT'))

    def putnum(self):
        self.rt.update(('putd', 'div'))
        if self.signed:
            self.rt.update(('putsd', 'neg')); self.a.ins('CALL', Ref('R_PUTSD'))
        else:
            self.a.ins('CALL', Ref('R_PUTD'))

    def text(self, s, node):
        a = self.a
        if not s: return
        s = s.replace('\n', '\r\n')
        if len(s) <= 2:
            for ch in s:
                a.ins('MVI', 'A', '%02X' % ord(ch)); a.ins('OUT', '04')
        else:
            a.ins('LXI', 'H', Ref(self.string(s.replace('\r\n', '\n'), node)))
            self.rt.add('puts'); a.ins('CALL', Ref('R_PUTS'))

    # ------------------------------------------------------------------ rutinas de apoyo
    def runtime(self):
        a = self.a; I = a.ins; L = a.label
        if 'mul' in self.rt:
            a.note('R_MUL: HL = HL * DE (16 bits, se pierde lo que pasa de 65535)')
            L('R_MUL'); I('MOV', 'B', 'H'); I('MOV', 'C', 'L'); I('LXI', 'H', '0000'); I('MVI', 'A', '10')
            L('R_ML1'); I('DAD', 'H'); I('XCHG'); I('DAD', 'H'); I('XCHG'); I('JNC', Ref('R_ML2'))
            I('DAD', 'B')
            L('R_ML2'); I('DCR', 'A'); I('JNZ', Ref('R_ML1')); I('RET')
        if 'div' in self.rt:
            a.note('R_DIV: HL = HL // DE,  DE = HL % DE')
            L('R_DIV'); I('MOV', 'B', 'D'); I('MOV', 'C', 'E'); I('XCHG'); I('LXI', 'H', '0000')
            I('MVI', 'A', '10')
            L('R_DV1'); I('PUSH', 'PSW')
            I('XCHG'); I('DAD', 'H'); I('XCHG')                       # DE <<= 1, CY = bit alto
            I('MOV', 'A', 'L'); I('RAL'); I('MOV', 'L', 'A')          # HL = HL << 1 | CY
            I('MOV', 'A', 'H'); I('RAL'); I('MOV', 'H', 'A')
            I('JC', Ref('R_DV3'))                                      # bit 16: siempre se resta
            I('MOV', 'A', 'L'); I('SUB', 'C'); I('MOV', 'L', 'A')
            I('MOV', 'A', 'H'); I('SBB', 'B'); I('MOV', 'H', 'A')
            I('JNC', Ref('R_DV4'))
            I('DAD', 'B'); I('JMP', Ref('R_DV5'))                      # no cabe: se restaura
            L('R_DV3'); I('MOV', 'A', 'L'); I('SUB', 'C'); I('MOV', 'L', 'A')
            I('MOV', 'A', 'H'); I('SBB', 'B'); I('MOV', 'H', 'A')
            L('R_DV4'); I('INX', 'D')                                  # bit del cociente = 1
            L('R_DV5'); I('POP', 'PSW'); I('DCR', 'A'); I('JNZ', Ref('R_DV1'))
            I('XCHG'); I('RET')
        if 'putd' in self.rt:
            a.note('R_PUTD: escribe HL en decimal por el puerto 4')
            L('R_PUTD'); I('XRA', 'A'); I('STA', Ref('R_CNT'))
            L('R_PD1'); I('LXI', 'D', '000A'); I('CALL', Ref('R_DIV')); I('PUSH', 'D')
            I('LDA', Ref('R_CNT')); I('INR', 'A'); I('STA', Ref('R_CNT'))
            I('MOV', 'A', 'H'); I('ORA', 'L'); I('JNZ', Ref('R_PD1'))
            L('R_PD2'); I('POP', 'D'); I('MOV', 'A', 'E'); I('ADI', '30'); I('OUT', '04')
            I('LDA', Ref('R_CNT')); I('DCR', 'A'); I('STA', Ref('R_CNT')); I('JNZ', Ref('R_PD2'))
            I('RET')
        if 'puts' in self.rt:
            a.note('R_PUTS: escribe el texto de HL (termina en 00) por el puerto 4')
            L('R_PUTS'); I('MOV', 'A', 'M'); I('ORA', 'A'); I('RZ'); I('OUT', '04'); I('INX', 'H')
            I('JMP', Ref('R_PUTS'))
        if 'input' in self.rt:
            a.note('R_INPUT: lee un numero de PuTTY por IN 02 (eco, signo -, retroceso, Enter) -> HL')
            L('R_INPUT'); I('LXI', 'H', '0000'); I('MVI', 'B', '00'); I('MVI', 'C', '00')
            L('R_IN1'); I('IN', '02'); I('ORA', 'A'); I('JZ', Ref('R_IN1'))
            I('CPI', '0D'); I('JZ', Ref('R_IN9'))
            I('CPI', '08'); I('JZ', Ref('R_IN5')); I('CPI', '7F'); I('JZ', Ref('R_IN5'))
            I('CPI', '2D'); I('JNZ', Ref('R_IN2'))
            I('MOV', 'A', 'C'); I('ORA', 'A'); I('JNZ', Ref('R_IN1'))         # '-' solo al principio
            I('MVI', 'B', '01'); I('INR', 'C'); I('MVI', 'A', '2D'); I('OUT', '04'); I('JMP', Ref('R_IN1'))
            L('R_IN2'); I('CPI', '30'); I('JC', Ref('R_IN1')); I('CPI', '3A'); I('JNC', Ref('R_IN1'))
            I('MOV', 'E', 'A'); I('MOV', 'A', 'C'); I('SUB', 'B'); I('CPI', '05'); I('JNC', Ref('R_IN1'))  # 5 cifras
            I('MOV', 'A', 'E'); I('OUT', '04'); I('SUI', '30')
            I('PUSH', 'B'); I('MOV', 'B', 'H'); I('MOV', 'C', 'L')
            I('DAD', 'H'); I('DAD', 'H'); I('DAD', 'B'); I('DAD', 'H')          # HL = 10 * HL
            I('MOV', 'C', 'A'); I('MVI', 'B', '00'); I('DAD', 'B')              # + cifra
            I('POP', 'B'); I('INR', 'C'); I('JMP', Ref('R_IN1'))
            L('R_IN5'); I('MOV', 'A', 'C'); I('ORA', 'A'); I('JZ', Ref('R_IN1'))   # retroceso
            I('DCR', 'C'); I('MVI', 'A', '08'); I('OUT', '04'); I('MVI', 'A', '20'); I('OUT', '04')
            I('MVI', 'A', '08'); I('OUT', '04')
            I('MOV', 'A', 'C'); I('ORA', 'A'); I('JNZ', Ref('R_IN6'))
            I('MOV', 'A', 'B'); I('ORA', 'A'); I('JZ', Ref('R_IN6'))
            I('MVI', 'B', '00'); I('JMP', Ref('R_IN1'))                         # se borro el '-'
            L('R_IN6'); I('PUSH', 'B'); I('LXI', 'D', '000A'); I('CALL', Ref('R_DIV')); I('POP', 'B')
            I('JMP', Ref('R_IN1'))
            L('R_IN9'); I('MVI', 'A', '0D'); I('OUT', '04'); I('MVI', 'A', '0A'); I('OUT', '04')
            I('MOV', 'A', 'B'); I('ORA', 'A'); I('RZ'); I('JMP', Ref('R_NEG'))
        if 'sdiv' in self.rt:
            a.note('R_SDIV: division con signo (cociente hacia cero; el residuo lleva el signo del dividendo)')
            L('R_SDIV'); I('MOV', 'A', 'H'); I('STA', Ref('R_SGN1')); I('XRA', 'D'); I('STA', Ref('R_SGN2'))
            I('MOV', 'A', 'H'); I('ORA', 'A'); I('JP', Ref('R_SD1')); I('CALL', Ref('R_NEG'))
            L('R_SD1'); I('MOV', 'A', 'D'); I('ORA', 'A'); I('JP', Ref('R_SD2'))
            I('XCHG'); I('CALL', Ref('R_NEG')); I('XCHG')
            L('R_SD2'); I('CALL', Ref('R_DIV'))
            I('LDA', Ref('R_SGN2')); I('ORA', 'A'); I('JP', Ref('R_SD3')); I('CALL', Ref('R_NEG'))
            L('R_SD3'); I('LDA', Ref('R_SGN1')); I('ORA', 'A'); I('RP')
            I('XCHG'); I('CALL', Ref('R_NEG')); I('XCHG'); I('RET')
        if 'putsd' in self.rt:
            a.note('R_PUTSD: escribe HL con signo en decimal')
            L('R_PUTSD'); I('MOV', 'A', 'H'); I('ORA', 'A'); I('JP', Ref('R_PUTD'))
            I('MVI', 'A', '2D'); I('OUT', '04'); I('CALL', Ref('R_NEG')); I('JMP', Ref('R_PUTD'))
        if 'sqr' in self.rt:
            a.note('R_SQR: HL = raiz cuadrada entera de HL (restando 1, 3, 5, 7 ...)')
            L('R_SQR'); I('LXI', 'D', '0001'); I('LXI', 'B', '0000')
            L('R_SQ1'); I('MOV', 'A', 'L'); I('SUB', 'E'); I('MOV', 'L', 'A')
            I('MOV', 'A', 'H'); I('SBB', 'D'); I('MOV', 'H', 'A'); I('JC', Ref('R_SQ2'))
            I('INX', 'B'); I('INX', 'D'); I('INX', 'D'); I('JMP', Ref('R_SQ1'))
            L('R_SQ2'); I('MOV', 'H', 'B'); I('MOV', 'L', 'C'); I('RET')
        if 'neg' in self.rt:
            a.note('R_NEG: HL = -HL (complemento a 2)')
            L('R_NEG'); I('MOV', 'A', 'L'); I('CMA'); I('MOV', 'L', 'A')
            I('MOV', 'A', 'H'); I('CMA'); I('MOV', 'H', 'A'); I('INX', 'H'); I('RET')
        if 'putd' in self.rt:
            L('R_CNT'); a.data([0])
        if 'sdiv' in self.rt:
            L('R_SGN1'); a.data([0]); L('R_SGN2'); a.data([0])


# ============================================================================ simulacion y envio
def simulate(image, org, sw, maxstates, keys=b''):
    mem = [0] * 65536
    for k, v in image.items(): mem[k] = v
    c = R.CPU(mem, start=org, sw=sw)
    c.inq = list(keys)
    n = 0
    while not c.halt and n < maxstates and c.in_wait < 3:
        c.step(); n += 1
    return c, n, mem


def keys_of(entrada):
    """'12,-5,3' -> teclas '12<Enter>-5<Enter>3<Enter>'"""
    if not entrada: return b''
    return b''.join(v.strip().encode('ascii') + b'\r' for v in entrada.split(','))


def report(c, n):
    print('\nSimulacion (modelo SAP-3):')
    if c.out4:
        print('--- PuTTY ---'); print(bytes(c.out4).decode('latin-1').replace('\r', ''), end='')
        print('\n-------------' if c.out4[-1] != 0x0A else '-------------')
    if c.out3:
        print('OUT 3:', ' '.join('%02Xh' % v for v in c.out3[:20]) + (' ...' if len(c.out3) > 20 else ''))
    if c.halt:
        print('HLT en %04X  -  %d estados T  =  %.2f s con G (10 kHz)' % ((c.pc - 1) & 0xFFFF, n, n / 10000))
    elif c.in_wait >= 3:
        print('El programa espera un dato (INPUT). Para simular, de los datos con --entrada, por ejemplo:'
              '  --entrada 2,-4,-6')
    else:
        print('No termino en %d estados T (ciclo infinito?)' % n)


def send(lines, port, org, wait_s, interactive=False):
    try:
        import serial
    except ImportError:
        print('Para enviar a la tarjeta instale pyserial:  pip install pyserial'); return
    print('\nAbriendo %s (cierre PuTTY e INTegra antes)...' % port)
    try:
        s = serial.Serial(port, 115200, timeout=0.05)
        _send(s, lines, org, wait_s, interactive)
    except serial.SerialException as ex:
        print('\n\nProblema con el puerto %s: %s' % (port, ex))
        print('Revise que PuTTY e INTegra esten cerrados y que la tarjeta este conectada;'
              ' si reprogramo la tarjeta, vuelva a ejecutar el comando.')


def _send(s, lines, org, wait_s, interactive):

    def until(mark, t):
        buf = b''; t0 = time.time()
        while time.time() - t0 < t:
            buf += s.read(256)
            if mark in buf: break
        return buf

    s.write(b'\r'); until(b'> ', 2)
    s.write(b'X\r'); until(b'> ', 2)
    for i, ln in enumerate(lines):
        s.write(ln.encode('ascii') + b'\r')
        r = until(b'> ', 3)
        if b'ERROR' in r or b'> ' not in r:
            print('La tarjeta no acepto la linea %d: %s\n%s' % (i + 1, ln, r.decode('latin-1')))
            s.close(); return
        sys.stdout.write('\rCargando %d / %d lineas' % (i + 1, len(lines))); sys.stdout.flush()
    try:
        import msvcrt                                    # teclado de Windows, tecla por tecla
    except ImportError:
        msvcrt = None
    if interactive:
        wait_s = max(wait_s, 1800)
        print('\nEl programa pide datos: escribalos aqui y presione Enter.  Esc detiene el programa.')
    print('\nEjecutando con G %04X  (espero hasta %d s; Ctrl+C para dejar de esperar) ...\n' % (org, wait_s))
    s.write(b'G %04X\r' % org)
    t0 = time.time(); buf = b''
    try:
        while time.time() - t0 < wait_s:
            d = s.read(256)
            if d:
                buf += d
                sys.stdout.write(d.decode('latin-1').replace('\r', '')); sys.stdout.flush()
                if b'HLT en' in buf and buf.rstrip().endswith(b'>'): break
                if b'DETENIDO' in buf: break
            if msvcrt is not None and msvcrt.kbhit():
                k = msvcrt.getwch()
                if k in ('\x00', '\xe0'): msvcrt.getwch(); continue      # flechas, F1...
                if k == '\x03': raise KeyboardInterrupt
                if k == '\x08': k = '\x7f'
                s.write(k.encode('latin-1', 'ignore'))
    except KeyboardInterrupt:
        print('\n(dejo de esperar; el programa sigue corriendo en la tarjeta)')
    s.close()
    if b'HLT en' not in buf:
        print('\n(se acabo el tiempo de espera; use --tiempo 120 para esperar mas, o en PuTTY escriba G)')
    print('\n(puerto cerrado; puede abrir PuTTY de nuevo)')


def fix_argv():
    """permite  --entrada -5,3  (argparse tomaria -5 como opcion)"""
    a = sys.argv
    for i in range(len(a) - 1):
        if a[i] == '--entrada':
            a[i:i + 2] = ['--entrada=' + a[i + 1]]
            break


def main():
    fix_argv()
    ap = argparse.ArgumentParser(description='Compila Python reducido al ensamblador del SAP-3 (8085)')
    ap.add_argument('programa')
    ap.add_argument('--org', default='0800', help='direccion de inicio (hex), por omision 0800')
    ap.add_argument('--sw', default='00', help='interruptores para la simulacion (hex)')
    ap.add_argument('--puerto', help='COMx de la AMIBA 7 para cargar y ejecutar (requiere pyserial)')
    ap.add_argument('--tiempo', type=float, default=None, help='segundos a esperar la ejecucion en la tarjeta (por omision, lo que dura la simulacion + 20 s)')
    ap.add_argument('--max', type=int, default=20_000_000, help='estados T maximos en la simulacion')
    ap.add_argument('--entrada', help='datos para input() en la simulacion, separados por comas: 12,-5')
    args = ap.parse_args()
    org = int(args.org, 16)
    src = open(args.programa, encoding='utf-8').read()
    try:
        comp = Compiler(src); asm = comp.compile(); asm_rt = comp.rt
        image, lines, lst, labels, end = asm.assemble(org)
    except (CompileError, SyntaxError) as ex:
        print('ERROR:', ex); sys.exit(1)
    base = os.path.splitext(args.programa)[0]
    open(base + '.asm', 'w').write('\n'.join(lines) + '\n')
    open(base + '.lst', 'w').write('\n'.join(lst) + '\n')
    # comprobacion: las lineas producen exactamente la imagen con el ensamblador del monitor
    mem = [0] * 65536
    R.assemble_lines(lines, mem)
    assert all(mem[k] == v for k, v in image.items())
    print('%s: %d lineas, %04XH-%04XH (%d bytes)  ->  %s.asm  %s.lst' %
          (args.programa, len(lines), org, end - 1, end - org, base, base))
    c, n, _ = simulate(image, org, int(args.sw, 16), args.max, keys_of(args.entrada))
    report(c, n)
    if args.puerto:
        send(lines, args.puerto, org, args.tiempo if args.tiempo else n / 10000 * 1.3 + 20,
             interactive='input' in asm_rt)


if __name__ == '__main__':
    main()
