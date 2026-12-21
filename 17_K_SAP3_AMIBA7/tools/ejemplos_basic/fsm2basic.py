#!/usr/bin/env python3
"""
fsm2basic.py - Pasa una maquina de estados (archivo .json) a Tiny BASIC
del BYOC-24, la prueba en la PC y la envia a la AMIBA 7 por el puerto serie.

Uso:
  python fsm2basic.py semaforo_sm2.json                 # genera semaforo_sm2.bas
  python fsm2basic.py semaforo_sm2.json --simular 45    # corre 45 s simulados en la PC
  python fsm2basic.py --calibrar COM5                   # mide cuantas vueltas de RPT da en 1 s
  python fsm2basic.py semaforo_sm2.json --k 30000 --enviar COM5 --run

Requisitos: Python 3.8+. Para --enviar y --calibrar: pip install pyserial

Reglas del BASIC que respeta el generador (Apendice C.7 del manual):
  - No hay FOR/NEXT: las esperas se hacen con RPT.
  - POKE sin espacio despues de la coma.
  - Ninguna condicion de IF empieza con parentesis.
  - Lineas numeradas; LIST, RUN, NEW y LOAD sin numero.
"""
import argparse
import json
import re
import sys
import time

# ---------------------------------------------------------------------------
# 1. Generador: JSON -> Tiny BASIC
# ---------------------------------------------------------------------------

DISPATCH = 100      # lineas 100, 110, ... saltan al bloque del estado
LOOP = 800          # espera 1 s, t=t+1, regresa al despacho
DELAY = 900         # subrutina de espera
BLOCK = 1000        # el estado i empieza en 1000 + 100*i


def generar(fsm, k):
    estados = fsm["estados"]
    num = {e["nombre"]: i + 1 for i, e in enumerate(estados)}
    if fsm["inicial"] not in num:
        raise SystemExit("El estado inicial no existe: " + fsm["inicial"])
    for e in estados:
        if e["siguiente"] not in num:
            raise SystemExit("Estado siguiente desconocido: " + e["siguiente"])
    reinicio = fsm.get("reinicia_contador_en")
    addr = fsm.get("led_addr")

    L = []
    L.append((10, "rem " + fsm.get("nombre", "maquina de estados")[:50]))
    L.append((20, "rem generado por fsm2basic.py"))
    L.append((30, "k=%d: s=%d: t=0" % (k, num[fsm["inicial"]])))
    for i, e in enumerate(estados):
        L.append((DISPATCH + 10 * i, "if s=%d then goto %d" % (i + 1, BLOCK + 100 * i)))
    L.append((LOOP, "gosub %d" % DELAY))
    L.append((LOOP + 10, "t=t+1"))
    L.append((LOOP + 20, "goto %d" % DISPATCH))
    L.append((DELAY, "d=0"))
    L.append((DELAY + 10, "d=d+1: rpt d<k"))
    L.append((DELAY + 20, "return"))

    for i, e in enumerate(estados):
        b = BLOCK + 100 * i
        sig = num[e["siguiente"]]
        n = b
        L.append((n, "rem " + e["nombre"])); n += 10
        L.append((n, "if t=%d then s=%d" % (e["hasta"], sig))); n += 10
        if e["siguiente"] == reinicio:
            L.append((n, "if s=%d then t=0" % sig)); n += 10
        if sig != i + 1:
            L.append((n, "if s=%d then goto %d" % (sig, DISPATCH))); n += 10
        L.append((n, 'print "t=";t;" %s %s"' % (e["nombre"], e.get("texto", "")))); n += 10
        if addr is not None:
            L.append((n, "poke %d,%d" % (addr, e.get("leds", 0)))); n += 10
        L.append((n, "goto %d" % LOOP))

    L.sort()
    return ["%d %s" % (ln, txt) for ln, txt in L]


def revisar(lineas):
    """Avisa si alguna linea rompe las reglas del Apendice C.7."""
    problemas = []
    for l in lineas:
        if re.search(r"\bpoke\s+[^:]*,\s", l, re.I):
            problemas.append("POKE con espacio despues de la coma: " + l)
        if re.search(r"\bif\s*\(", l, re.I):
            problemas.append("IF que empieza con parentesis: " + l)
        if re.search(r"\b(for|next)\b", l, re.I):
            problemas.append("FOR/NEXT no existe en este BASIC: " + l)
        if len(l) > 72:
            problemas.append("Linea muy larga (%d caracteres): %s" % (len(l), l))
    return problemas


# ---------------------------------------------------------------------------
# 2. Simulador del subconjunto de Tiny BASIC que usa el generador
# ---------------------------------------------------------------------------

class Expr:
    """Evaluador de expresiones enteras: + - * / ( ) y comparaciones."""
    TOK = re.compile(r"\s*(\d+|[a-z]|<=|>=|<>|[-+*/()=<>])", re.I)

    def __init__(self, texto, vars_):
        self.t = self.TOK.findall(texto)
        if "".join(self.t).replace(" ", "") != texto.replace(" ", ""):
            raise ValueError("Expresion no reconocida: " + texto)
        self.i = 0
        self.v = vars_

    def ver(self):
        return self.t[self.i] if self.i < len(self.t) else None

    def tomar(self):
        x = self.ver(); self.i += 1; return x

    def condicion(self):
        a = self.suma()
        op = self.ver()
        if op in ("=", "<", ">", "<=", ">=", "<>"):
            self.tomar()
            b = self.suma()
            return int({"=": a == b, "<": a < b, ">": a > b, "<=": a <= b,
                        ">=": a >= b, "<>": a != b}[op])
        return a

    def suma(self):
        a = self.prod()
        while self.ver() in ("+", "-"):
            op = self.tomar(); b = self.prod()
            a = a + b if op == "+" else a - b
        return a

    def prod(self):
        a = self.unario()
        while self.ver() in ("*", "/"):
            op = self.tomar(); b = self.unario()
            a = a * b if op == "*" else int(a / b)
        return a

    def unario(self):
        if self.ver() == "-":
            self.tomar(); return -self.unario()
        x = self.tomar()
        if x == "(":
            a = self.suma(); self.tomar(); return a
        if x is not None and x.isdigit():
            return int(x)
        if x is not None and x.isalpha():
            return self.v.get(x.lower(), 0)
        raise ValueError("Expresion incompleta")


def partir(linea):
    """Separa una linea en sentencias por ':' fuera de comillas."""
    partes, actual, q = [], "", False
    for c in linea:
        if c == '"':
            q = not q
        if c == ":" and not q:
            partes.append(actual.strip()); actual = ""
        else:
            actual += c
    partes.append(actual.strip())
    return [p for p in partes if p]


def simular(lineas, segundos, k_sim=3):
    prog = {}
    for l in lineas:
        n, txt = l.split(" ", 1)
        prog[int(n)] = partir(txt)
    orden = sorted(prog)
    v, pila, salida = {}, [], []
    pc = 0
    pasos = 0

    def ejecutar(st):
        """Devuelve ('sig',), ('salta', linea), ('rpt',) o ('fin',)."""
        s = st.strip()
        low = s.lower()
        if low.startswith("rem"):
            return ("sig",)
        if low.startswith("if "):
            m = re.match(r"if\s+(.*?)\s+then\s+(.*)", s, re.I)
            if not m:
                raise SyntaxError(s)
            if Expr(m.group(1), v).condicion():
                return ejecutar(m.group(2))
            return ("sig",)
        if low.startswith("goto"):
            return ("salta", int(s[4:]))
        if low.startswith("gosub"):
            pila.append(pc)
            return ("salta", int(s[5:]))
        if low == "return":
            return ("vuelve",)
        if low.startswith("rpt"):
            return ("rpt",) if Expr(s[3:], v).condicion() else ("sig",)
        if low.startswith("poke"):
            a, b = s[4:].split(",")
            salida.append("   [poke %d,%d]" % (Expr(a, v).suma(), Expr(b, v).suma()))
            return ("sig",)
        if low.startswith("print"):
            out = ""
            for trozo in re.findall(r'"[^"]*"|[^;]+', s[5:]):
                trozo = trozo.strip()
                if trozo.startswith('"'):
                    out += trozo[1:-1]
                elif trozo:
                    out += str(Expr(trozo, v).suma())
            salida.append(out)
            return ("sig",)
        if low in ("stop", "end"):
            return ("fin",)
        m = re.match(r"(?:let\s+)?([a-z])\s*=\s*(.*)", s, re.I)
        if m:
            v[m.group(1).lower()] = Expr(m.group(2), v).suma()
            return ("sig",)
        raise SyntaxError("Sentencia no soportada por el simulador: " + s)

    # La espera real usa k vueltas; en la simulacion se usan k_sim para ir rapido.
    while pc < len(orden):
        ln = orden[pc]
        sts = prog[ln]
        j, saltar = 0, None
        while j < len(sts):
            r = ejecutar(sts[j])
            if ln == 30 and "k" in v:
                v["k"] = k_sim
            pasos += 1
            if r[0] == "rpt":
                j = 0; continue
            if r[0] == "salta":
                saltar = orden.index(r[1]); break
            if r[0] == "vuelve":
                saltar = pila.pop() + 1; break
            if r[0] == "fin":
                return salida
            j += 1
        pc = saltar if saltar is not None else pc + 1
        # una linea de salida por segundo simulado
        if len([s for s in salida if not s.startswith("   [")]) >= segundos or pasos > 10_000_000:
            break
    return salida


# ---------------------------------------------------------------------------
# 3. Envio por el puerto serie
# ---------------------------------------------------------------------------

def abrir(puerto):
    try:
        import serial
    except ImportError:
        raise SystemExit("Falta pyserial: pip install pyserial")
    return serial.Serial(puerto, 115200, bytesize=8, parity="N", stopbits=1,
                         timeout=0.05, xonxoff=False, rtscts=False)


def esperar_prompt(sp, timeout=2.0):
    fin = time.time() + timeout
    buf = b""
    while time.time() < fin:
        buf += sp.read(256)
        if buf.rstrip().endswith(b">"):
            return buf.decode(errors="replace")
    return buf.decode(errors="replace")


def teclear(sp, texto, retardo=0.003):
    """Escribe caracter por caracter, como si se tecleara en PuTTY."""
    for c in texto:
        sp.write(c.encode())
        time.sleep(retardo)
    sp.write(b"\r")


def enviar(puerto, lineas, run):
    sp = abrir(puerto)
    sp.reset_input_buffer()
    sp.write(b"\r")
    print(esperar_prompt(sp).strip() or "(sin respuesta; revisa SW1, PB1 y el puerto)")
    teclear(sp, "new"); esperar_prompt(sp)
    for l in lineas:
        teclear(sp, l)
        r = esperar_prompt(sp)
        if "error" in r.lower():
            print("El BASIC respondio con error en:", l, "\n", r)
            sp.close(); sys.exit(1)
        print("  ok", l)
    if run:
        teclear(sp, "run")
        print("--- salida de la AMIBA 7 (Ctrl+C para salir) ---")
        try:
            while True:
                d = sp.read(256)
                if d:
                    sys.stdout.write(d.decode(errors="replace")); sys.stdout.flush()
        except KeyboardInterrupt:
            pass
    sp.close()


def calibrar(puerto, n=20000):
    prog = ["10 d=0", "20 d=d+1: rpt d<%d" % n, '30 print "fin"']
    sp = abrir(puerto)
    sp.reset_input_buffer()
    sp.write(b"\r"); esperar_prompt(sp)
    teclear(sp, "new"); esperar_prompt(sp)
    for l in prog:
        teclear(sp, l); esperar_prompt(sp)
    sp.reset_input_buffer()
    teclear(sp, "run")
    t0 = time.time(); buf = b""
    while b"fin" not in buf and time.time() - t0 < 120:
        buf += sp.read(64)
    dt = time.time() - t0
    sp.close()
    if b"fin" not in buf:
        raise SystemExit("No llego 'fin' en 120 s.")
    k = int(n / dt)
    print("%d vueltas en %.2f s  ->  usa --k %d" % (n, dt, k))
    return k


# ---------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description="Maquina de estados (.json) a Tiny BASIC BYOC-24")
    ap.add_argument("json", nargs="?", help="descripcion de la maquina de estados")
    ap.add_argument("--k", type=int, default=20000, help="vueltas de RPT por segundo (usa --calibrar)")
    ap.add_argument("-o", "--salida", help="archivo .bas (por omision, el nombre del .json)")
    ap.add_argument("--simular", type=int, metavar="SEG", help="corre SEG segundos simulados en la PC")
    ap.add_argument("--enviar", metavar="PUERTO", help="teclea el programa en la AMIBA 7 (COM5, /dev/ttyUSB1...)")
    ap.add_argument("--run", action="store_true", help="despues de enviarlo, ejecuta run y muestra la salida")
    ap.add_argument("--calibrar", metavar="PUERTO", help="mide la velocidad de RPT en la tarjeta")
    a = ap.parse_args()

    if a.calibrar:
        calibrar(a.calibrar)
        if not a.json:
            return
    if not a.json:
        ap.error("falta el archivo .json")

    with open(a.json, encoding="utf-8") as f:
        fsm = json.load(f)
    lineas = generar(fsm, a.k)
    for p in revisar(lineas):
        print("AVISO:", p)
    destino = a.salida or re.sub(r"\.json$", "", a.json) + ".bas"
    with open(destino, "w", encoding="ascii", errors="replace", newline="\r\n") as f:
        f.write("\n".join(lineas) + "\n")
    print("Generado %s (%d lineas)" % (destino, len(lineas)))

    if a.simular:
        for s in simular(lineas, a.simular):
            print(s)
    if a.enviar:
        enviar(a.enviar, lineas, a.run)


if __name__ == "__main__":
    main()
