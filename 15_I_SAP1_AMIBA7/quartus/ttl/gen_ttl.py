#!/usr/bin/env python3
"""
SAP-1 a nivel de chips TTL (Malvino & Brown, Figs. 10-12 a 10-15).
Una sola descripcion (lista de conexiones pin a pin) genera:
  * modelos VHDL de cada 74xx           -> src/ttl/
  * simbolos .bsf con numeros de pin    -> quartus/ttl/
  * esquematico sap1_ttl_core.bdf y top sap1_ttl_c5g_top.bdf
  * y se SIMULA aqui mismo para verificar el cableado.
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_bdf as G

ROOT = sys.argv[1]
SRC = os.path.join(ROOT, 'src', 'ttl')
QD = os.path.join(ROOT, 'quartus', 'ttl')
os.makedirs(SRC, exist_ok=True); os.makedirs(QD, exist_ok=True)

# ============================================================= biblioteca TTL
# pin: (nombre, 'in'|'out'|'tri')
def gates2(a='A', b='B', y='Y'):
    return {1:('1'+a,'in'),2:('1'+b,'in'),3:('1'+y,'out'),4:('2'+a,'in'),5:('2'+b,'in'),6:('2'+y,'out'),
            9:('3'+a,'in'),10:('3'+b,'in'),8:('3'+y,'out'),12:('4'+a,'in'),13:('4'+b,'in'),11:('4'+y,'out')}
LIB = {
 '7400': dict(desc='4 NAND de 2 entradas', pins=gates2()),
 '7408': dict(desc='4 AND de 2 entradas', pins=gates2()),
 '7486': dict(desc='4 XOR de 2 entradas', pins=gates2()),
 '7404': dict(desc='6 inversores', pins={1:('1A','in'),2:('1Y','out'),3:('2A','in'),4:('2Y','out'),
             5:('3A','in'),6:('3Y','out'),9:('4A','in'),8:('4Y','out'),11:('5A','in'),10:('5Y','out'),
             13:('6A','in'),12:('6Y','out')}),
 '7410': dict(desc='3 NAND de 3 entradas', pins={1:('1A','in'),2:('1B','in'),13:('1C','in'),12:('1Y','out'),
             3:('2A','in'),4:('2B','in'),5:('2C','in'),6:('2Y','out'),9:('3A','in'),10:('3B','in'),
             11:('3C','in'),8:('3Y','out')}),
 '7420': dict(desc='2 NAND de 4 entradas', pins={1:('1A','in'),2:('1B','in'),4:('1C','in'),5:('1D','in'),
             6:('1Y','out'),9:('2A','in'),10:('2B','in'),12:('2C','in'),13:('2D','in'),8:('2Y','out')}),
 '74LS83': dict(desc='sumador completo de 4 bits', pins={10:('A1','in'),8:('A2','in'),3:('A3','in'),
             1:('A4','in'),11:('B1','in'),7:('B2','in'),4:('B3','in'),16:('B4','in'),13:('C0','in'),
             9:('S1','out'),6:('S2','out'),2:('S3','out'),15:('S4','out'),14:('C4','out')}),
 '74LS126': dict(desc='4 buffers de tres estados (OE activo en alto)', pins={2:('1A','in'),1:('1OE','in'),
             3:('1Y','tri'),5:('2A','in'),4:('2OE','in'),6:('2Y','tri'),9:('3A','in'),10:('3OE','in'),
             8:('3Y','tri'),12:('4A','in'),13:('4OE','in'),11:('4Y','tri')}),
 '74LS157': dict(desc='multiplexor 2 a 1 de 4 bits', pins={1:('S','in'),15:('Gn','in'),2:('1A','in'),
             3:('1B','in'),4:('1Y','out'),5:('2A','in'),6:('2B','in'),7:('2Y','out'),11:('3A','in'),
             10:('3B','in'),9:('3Y','out'),14:('4A','in'),13:('4B','in'),12:('4Y','out')}),
 '74LS173': dict(desc='registro de 4 bits con salidas de tres estados', pins={1:('M','in'),2:('N','in'),
             7:('CLK','in'),9:('G1n','in'),10:('G2n','in'),15:('CLR','in'),14:('D1','in'),13:('D2','in'),
             12:('D3','in'),11:('D4','in'),3:('Q1','tri'),4:('Q2','tri'),5:('Q3','tri'),6:('Q4','tri')}),
 '74LS107': dict(desc='2 flip-flops JK maestro-esclavo (flanco negativo)', pins={1:('1J','in'),4:('1K','in'),
             12:('1CLK','in'),13:('1CLRn','in'),3:('1Q','out'),2:('1Qn','out'),8:('2J','in'),11:('2K','in'),
             9:('2CLK','in'),10:('2CLRn','in'),5:('2Q','out'),6:('2Qn','out')}),
 '74189': dict(desc='RAM 16x4 con salidas invertidas de tres estados', pins={1:('A0','in'),15:('A1','in'),
             14:('A2','in'),13:('A3','in'),2:('MEn','in'),3:('WEn','in'),4:('D1','in'),6:('D2','in'),
             10:('D3','in'),12:('D4','in'),5:('Q1n','tri'),7:('Q2n','tri'),9:('Q3n','tri'),11:('Q4n','tri')}),
}
def ent(chip): return 'ttl_' + chip.lower()
def port(pin, name): return f'p{pin}_{name}'

# ------------------------------------------------------------- modelos VHDL
def vhdl_model(chip):
    P = LIB[chip]['pins']
    pp = sorted(P.items())
    decl = []
    for pin, (n, d) in pp:
        decl.append(f'        {port(pin, n):12s} : {"in " if d == "in" else "out"} std_logic')
    s = lambda pin: port(pin, P[pin][0])
    body = []
    if chip in ('7400', '7408', '7486'):
        op = {'7400': 'nand', '7408': 'and', '7486': 'xor'}[chip]
        for a, b, y in ((1, 2, 3), (4, 5, 6), (9, 10, 8), (12, 13, 11)):
            body.append(f'    {s(y)} <= {s(a)} {op} {s(b)};')
    elif chip == '7404':
        for a, y in ((1, 2), (3, 4), (5, 6), (9, 8), (11, 10), (13, 12)):
            body.append(f'    {s(y)} <= not {s(a)};')
    elif chip == '7410':
        for a, b, c, y in ((1, 2, 13, 12), (3, 4, 5, 6), (9, 10, 11, 8)):
            body.append(f'    {s(y)} <= not ({s(a)} and {s(b)} and {s(c)});')
    elif chip == '7420':
        for a, b, c, d, y in ((1, 2, 4, 5, 6), (9, 10, 12, 13, 8)):
            body.append(f'    {s(y)} <= not ({s(a)} and {s(b)} and {s(c)} and {s(d)});')
    elif chip == '74LS83':
        body += ['    signal_dummy_removed : block',
                 '        signal r : unsigned(4 downto 0);',
                 '    begin',
                 f"        r <= unsigned'('0' & {s(1)} & {s(3)} & {s(8)} & {s(10)}) + unsigned'('0' & {s(16)} & {s(4)} & {s(7)} & {s(11)})",
                 f"             + unsigned'(\"0000\" & {s(13)});",
                 f'        {s(15)} <= r(3); {s(2)} <= r(2); {s(6)} <= r(1); {s(9)} <= r(0); {s(14)} <= r(4);',
                 '    end block;']
        body[0] = '    b_sum : block'
    elif chip == '74LS126':
        for a, oe, y in ((2, 1, 3), (5, 4, 6), (9, 10, 8), (12, 13, 11)):
            body.append(f"    {s(y)} <= {s(a)} when {s(oe)} = '1' else 'Z';")
    elif chip == '74LS157':
        for a, b, y in ((2, 3, 4), (5, 6, 7), (11, 10, 9), (14, 13, 12)):
            body.append(f"    {s(y)} <= '0' when {s(15)} = '1' else {s(b)} when {s(1)} = '1' else {s(a)};")
    elif chip == '74LS173':
        body += ['    signal_q : block',
                 '        signal q : std_logic_vector(1 to 4) := (others => \'0\');',
                 '        signal oe : std_logic;',
                 '    begin',
                 f'        process ({s(7)}, {s(15)})',
                 '        begin',
                 f"            if {s(15)} = '1' then",
                 "                q <= (others => '0');",
                 f"            elsif rising_edge({s(7)}) then",
                 f"                if {s(9)} = '0' and {s(10)} = '0' then",
                 f'                    q <= {s(14)} & {s(13)} & {s(12)} & {s(11)};',
                 '                end if;',
                 '            end if;',
                 '        end process;',
                 f"        oe <= not ({s(1)} or {s(2)});",
                 f"        {s(3)} <= q(1) when oe = '1' else 'Z';",
                 f"        {s(4)} <= q(2) when oe = '1' else 'Z';",
                 f"        {s(5)} <= q(3) when oe = '1' else 'Z';",
                 f"        {s(6)} <= q(4) when oe = '1' else 'Z';",
                 '    end block;']
        body[0] = '    b_reg : block'
    elif chip == '74LS107':
        for j, k, c, r, q, qn, nm in ((1, 4, 12, 13, 3, 2, 'ff1'), (8, 11, 9, 10, 5, 6, 'ff2')):
            body += [f'    {nm} : block',
                     "        signal q : std_logic := '0';",
                     '    begin',
                     f'        process ({s(c)}, {s(r)})',
                     '        begin',
                     f"            if {s(r)} = '0' then",
                     "                q <= '0';",
                     f"            elsif falling_edge({s(c)}) then",
                     f"                if {s(j)} = '1' and {s(k)} = '1' then q <= not q;",
                     f"                elsif {s(j)} = '1' then q <= '1';",
                     f"                elsif {s(k)} = '1' then q <= '0';",
                     '                end if;',
                     '            end if;',
                     '        end process;',
                     f'        {s(q)} <= q;',
                     f'        {s(qn)} <= not q;',
                     '    end block;']
    elif chip == '74189':
        body += ['    b_ram : block',
                 '        type mem_t is array (0 to 15) of std_logic_vector(1 to 4);',
                 "        signal mem : mem_t := (others => (others => '0'));",
                 '        signal a : natural range 0 to 15;',
                 '        signal q : std_logic_vector(1 to 4);',
                 '        signal oe : std_logic;',
                 '    begin',
                 f'        a <= to_integer(unsigned\'({s(13)} & {s(14)} & {s(15)} & {s(1)}));',
                 '        -- escritura: el dato queda guardado al terminar el pulso WE\' con ME\' = 0',
                 f'        process ({s(3)})',
                 '        begin',
                 f"            if rising_edge({s(3)}) then",
                 f"                if {s(2)} = '0' then",
                 f'                    mem(a) <= {s(4)} & {s(6)} & {s(10)} & {s(12)};',
                 '                end if;',
                 '            end if;',
                 '        end process;',
                 '        q  <= mem(a);',
                 f"        oe <= (not {s(2)}) and {s(3)};",
                 '        -- salidas INVERTIDAS (complemento del dato guardado)',
                 f"        {s(5)}  <= not q(1) when oe = '1' else 'Z';",
                 f"        {s(7)}  <= not q(2) when oe = '1' else 'Z';",
                 f"        {s(9)}  <= not q(3) when oe = '1' else 'Z';",
                 f"        {s(11)} <= not q(4) when oe = '1' else 'Z';",
                 '    end block;']
    pins_txt = ', '.join(f'{pin}={n}' for pin, (n, d) in pp)
    txt = f"""-- ============================================================================
-- {chip} : {LIB[chip]['desc']}
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: {pins_txt}
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity {ent(chip)} is
    port (
{';' + chr(10)}
    );
end entity;

architecture rtl of {ent(chip)} is
begin
{chr(10).join(body)}
end architecture;
"""
    txt = txt.replace('{;' + chr(10) + '}', '')
    txt = txt.replace(f"    port (\n;\n\n    );", "    port (\n" + ';\n'.join(decl) + "\n    );")
    open(os.path.join(SRC, ent(chip) + '.vhd'), 'w').write(txt)

# registrar los chips en el generador de simbolos (entradas a la izq., salidas a la der.)
for chip, d in LIB.items():
    ports = [(port(p, n), 'in' if dd == 'in' else 'out', 1) for p, (n, dd) in sorted(d['pins'].items())]
    G.E[ent(chip)] = ports
G.E['tie'] = [('gnd', 'out', 1), ('vcc', 'out', 1)]

# ============================================================= lista de conexiones
# instancia -> (chip, {pin: red})
N = {}
def chipi(name, chip, conn): N[name] = (chip, conn)
GND, VCC = 'GND0', 'VCC5'

W = lambda i: f'w[{i}]'
# ---- Fig. 10-12  Contador de programa: C1, C2 (74LS107) + C3 (74LS126)
chipi('C2', '74LS107', {8: 'CP', 11: 'CP', 9: 'CLK_n', 10: 'CLR_n', 5: 'pc[0]', 6: None,
                        1: 'CP', 4: 'CP', 12: 'pc[0]', 13: 'CLR_n', 3: 'pc[1]', 2: None})
chipi('C1', '74LS107', {8: 'CP', 11: 'CP', 9: 'pc[1]', 10: 'CLR_n', 5: 'pc[2]', 6: None,
                        1: 'CP', 4: 'CP', 12: 'pc[2]', 13: 'CLR_n', 3: 'pc[3]', 2: None})
chipi('C3', '74LS126', {2: 'pc[3]', 1: 'EP', 3: W(3), 5: 'pc[2]', 4: 'EP', 6: W(2),
                        9: 'pc[1]', 10: 'EP', 8: W(1), 12: 'pc[0]', 13: 'EP', 11: W(0)})
# ---- MAR: C4 (74LS173) + C5 (74LS157)
def reg173(name, dbits, qnets, load_n, mn, clr):
    c = {1: mn, 2: mn, 7: 'CLK', 9: load_n, 10: load_n, 15: clr,
         14: dbits[0], 13: dbits[1], 12: dbits[2], 11: dbits[3],
         3: qnets[0], 4: qnets[1], 5: qnets[2], 6: qnets[3]}
    chipi(name, '74LS173', c)
nib = lambda f, hi: [f(i) for i in ((7, 6, 5, 4) if hi else (3, 2, 1, 0))]
reg173('C4', nib(W, 0), ['mar[3]', 'mar[2]', 'mar[1]', 'mar[0]'], 'LM_n', GND, GND)
chipi('C5', '74LS157', {1: 's2_run', 15: GND,
                        2: 's1_a[3]', 3: 'mar[3]', 4: 'ra[3]', 5: 's1_a[2]', 6: 'mar[2]', 7: 'ra[2]',
                        11: 's1_a[1]', 10: 'mar[1]', 9: 'ra[1]', 14: 's1_a[0]', 13: 'mar[0]', 12: 'ra[0]'})
# ---- RAM 16x8: C6 (nibble alto), C7 (nibble bajo), 74189. S2 -> ME' (compuerta S2)
for name, hi in (('C6', 1), ('C7', 0)):
    d = nib(lambda i: f's3_d[{i}]', hi); w = nib(W, hi)
    chipi(name, '74189', {1: 'ra[0]', 15: 'ra[1]', 14: 'ra[2]', 13: 'ra[3]', 2: 'ME_n', 3: 's4_we_n',
                          4: d[0], 6: d[1], 10: d[2], 12: d[3], 5: w[0], 7: w[1], 9: w[2], 11: w[3]})
# Interruptor S2 (RUN/PROG) del libro: en PROG pone ME' a tierra -> ME' = CE' AND RUN
chipi('S2', '7408', {1: 'CE_n', 2: 's2_run', 3: 'ME_n', 4: GND, 5: GND, 6: None,
                     9: GND, 10: GND, 8: None, 12: GND, 13: GND, 11: None})
# ---- Registro de instruccion: C8 (alto, dos estados -> decodificador), C9 (bajo, al bus)
reg173('C8', nib(W, 1), ['ir[7]', 'ir[6]', 'ir[5]', 'ir[4]'], 'LI_n', GND, 'CLR')
reg173('C9', nib(W, 0), nib(W, 0), 'LI_n', 'EI_n', GND)
# C9X: copia de C9 con salida siempre activa, SOLO para mostrar el operando en la LCD
reg173('C9X', nib(W, 0), ['ir[3]', 'ir[2]', 'ir[1]', 'ir[0]'], 'LI_n', GND, GND)
# ---- Fig. 10-13  Acumulador C10 (alto), C11 (bajo) + C12, C13 (74LS126, Ea)
reg173('C10', nib(W, 1), nib(lambda i: f'acc[{i}]', 1), 'LA_n', GND, GND)
reg173('C11', nib(W, 0), nib(lambda i: f'acc[{i}]', 0), 'LA_n', GND, GND)
def buf126(name, ins, outs, oe):
    chipi(name, '74LS126', {2: ins[0], 1: oe, 3: outs[0], 5: ins[1], 4: oe, 6: outs[1],
                            9: ins[2], 10: oe, 8: outs[2], 12: ins[3], 13: oe, 11: outs[3]})
buf126('C12', nib(lambda i: f'acc[{i}]', 1), nib(W, 1), 'EA')
buf126('C13', nib(lambda i: f'acc[{i}]', 0), nib(W, 0), 'EA')
# ---- Sumador-restador: C14, C15 (74LS86, inversor controlado por Su), C16, C17 (74LS83)
for name, hi in (('C14', 1), ('C15', 0)):
    b = nib(lambda i: f'b[{i}]', hi); x = nib(lambda i: f'bx[{i}]', hi)
    chipi(name, '7486', {1: b[0], 2: 'SU', 3: x[0], 4: b[1], 5: 'SU', 6: x[1],
                         9: b[2], 10: 'SU', 8: x[2], 12: b[3], 13: 'SU', 11: x[3]})
for name, hi, cin, cout in (('C16', 1, 'c4', None), ('C17', 0, 'SU', 'c4')):
    a = nib(lambda i: f'acc[{i}]', hi); x = nib(lambda i: f'bx[{i}]', hi); s = nib(lambda i: f'sum[{i}]', hi)
    chipi(name, '74LS83', {1: a[0], 3: a[1], 8: a[2], 10: a[3], 16: x[0], 4: x[1], 7: x[2], 11: x[3],
                           13: cin, 15: s[0], 2: s[1], 6: s[2], 9: s[3], 14: cout})
buf126('C18', nib(lambda i: f'sum[{i}]', 1), nib(W, 1), 'EU')
buf126('C19', nib(lambda i: f'sum[{i}]', 0), nib(W, 0), 'EU')
# ---- Registro B: C20 (alto), C21 (bajo).  Registro de salida: C22 (alto), C23 (bajo)
reg173('C20', nib(W, 1), nib(lambda i: f'b[{i}]', 1), 'LB_n', GND, GND)
reg173('C21', nib(W, 0), nib(lambda i: f'b[{i}]', 0), 'LB_n', GND, GND)
reg173('C22', nib(W, 1), nib(lambda i: f'out_reg[{i}]', 1), 'LO_n', GND, GND)
reg173('C23', nib(W, 0), nib(lambda i: f'out_reg[{i}]', 0), 'LO_n', GND, GND)
# ---- Fig. 10-14  Buffers de reloj y CLR: C27 (7404)
chipi('C27', '7404', {1: 'clk_raw', 2: 'clk_a', 3: 'clk_a', 4: 'CLK', 5: 'CLK', 6: 'CLK_n',
                      9: 'CLR', 8: 'CLR_n', 11: GND, 10: None, 13: GND, 12: None})
# ---- Fig. 10-15  Decodificador de instruccion: C31 (7404), C32-C34 (7420), C35 (7404)
chipi('C31', '7404', {1: 'ir[7]', 2: 'i7n', 3: 'ir[6]', 4: 'i6n', 5: 'ir[5]', 6: 'i5n',
                      9: 'ir[4]', 8: 'i4n', 11: GND, 10: None, 13: GND, 12: None})
chipi('C32', '7420', {1: 'i7n', 2: 'i6n', 4: 'i5n', 5: 'i4n', 6: 'lda_n',
                      9: 'i7n', 10: 'i6n', 12: 'i5n', 13: 'ir[4]', 8: 'add_n'})
chipi('C33', '7420', {1: 'i7n', 2: 'i6n', 4: 'ir[5]', 5: 'i4n', 6: 'sub_n',
                      9: 'ir[7]', 10: 'ir[6]', 12: 'ir[5]', 13: 'i4n', 8: 'out_n'})
chipi('C34', '7420', {1: 'ir[7]', 2: 'ir[6]', 4: 'ir[5]', 5: 'ir[4]', 6: 'HLT_n',
                      9: GND, 10: GND, 12: GND, 13: GND, 8: None})
chipi('C35', '7404', {1: 'lda_n', 2: 'LDA', 3: 'add_n', 4: 'ADD', 5: 'sub_n', 6: 'SUB',
                      9: 'out_n', 8: 'OUT', 11: 't_ring[0]', 10: 't1n', 13: 't_ring[2]', 12: 't3n'})
# ---- Contador en anillo: C36-C38 (74LS107).  t_ring[0] = T1 ... t_ring[5] = T6
T = lambda k: f't_ring[{k-1}]'
chipi('C38', '74LS107', {8: 't6n', 11: T(6), 9: 'CLK', 10: 'CLR_n', 5: 'r0', 6: T(1),
                         1: T(1), 4: 'r0', 12: 'CLK', 13: 'CLR_n', 3: T(2), 2: 't2n'})
chipi('C37', '74LS107', {8: T(2), 11: 't2n', 9: 'CLK', 10: 'CLR_n', 5: T(3), 6: 't3nq',
                         1: T(3), 4: 't3nq', 12: 'CLK', 13: 'CLR_n', 3: T(4), 2: 't4n'})
chipi('C36', '74LS107', {8: T(4), 11: 't4n', 9: 'CLK', 10: 'CLR_n', 5: T(5), 6: 't5n',
                         1: T(5), 4: 't5n', 12: 'CLK', 13: 'CLR_n', 3: T(6), 2: 't6n'})
# ---- Matriz de control: C39-C43 (7400), C44 (7420), C45 (7410), C46 (7400), C47-C48 (7404)
def nand4(name, g, extra=None):
    c = {}
    for (a, b, y), (x1, x2, out) in zip(((1, 2, 3), (4, 5, 6), (9, 10, 8), (12, 13, 11)), g):
        c[a], c[b], c[y] = x1, x2, out
    chipi(name, '7400', c)
U = (GND, GND, None)
nand4('C39', [(T(4), 'LDA', 'm39_3'), (T(4), 'ADD', 'm39_6'), (T(4), 'SUB', 'm39_8'), (T(5), 'LDA', 'm39_11')])
nand4('C40', [(T(5), 'ADD', 'm40_3'), (T(5), 'SUB', 'm40_6'), (T(4), 'LDA', 'm40_8'), (T(4), 'ADD', 'm40_11')])
nand4('C41', [(T(4), 'SUB', 'm41_3'), (T(5), 'LDA', 'm41_6'), (T(6), 'ADD', 'm41_8'), (T(6), 'SUB', 'm41_11')])
nand4('C42', [(T(4), 'OUT', 'm42_3'), (T(6), 'SUB', 'm42_6'), (T(6), 'ADD', 'm42_8'), (T(6), 'SUB', 'm42_11')])
nand4('C43', [(T(5), 'ADD', 'm43_3'), (T(5), 'SUB', 'm43_6'), (T(4), 'OUT', 'LO_n'), U])
chipi('C44', '7420', {1: 't1n', 2: 'm39_3', 4: 'm39_6', 5: 'm39_8', 6: 'lm',
                      9: 't3n', 10: 'm39_11', 12: 'm40_3', 13: 'm40_6', 8: 'ce'})
chipi('C45', '7410', {1: 'm40_8', 2: 'm40_11', 13: 'm41_3', 12: 'ei',
                      3: 'm41_6', 4: 'm41_8', 5: 'm41_11', 6: 'la', 9: GND, 10: GND, 11: GND, 8: None})
nand4('C46', [('m42_8', 'm42_11', 'EU'), ('m43_3', 'm43_6', 'lb'), U, U])
chipi('C47', '7404', {1: 'lm', 2: 'LM_n', 3: 'ce', 4: 'CE_n', 5: T(3), 6: 'LI_n',
                      9: 'ei', 8: 'EI_n', 11: 'la', 10: 'LA_n', 13: 'm42_3', 12: 'EA'})
chipi('C48', '7404', {1: 'm42_6', 2: 'SU', 3: 'lb', 4: 'LB_n', 5: GND, 6: None,
                      9: GND, 8: None, 11: GND, 10: None, 13: GND, 12: None})
# Cp = T2 y Ep = T1 van directo del contador en anillo (Fig. 10-15)
ALIAS = {'CP': T(2), 'EP': T(1)}
CHIPS_ORDER = list(N.keys())

def net(n):
    return ALIAS.get(n, n)

# ============================================================= simulador
class Sim:
    def __init__(self):
        self.v = {GND: 0, VCC: 1}
        self.st = {}          # estado interno por instancia
        self.prev = {}
        for name, (chip, c) in N.items():
            if chip == '74LS173': self.st[name] = [0, 0, 0, 0]
            if chip == '74LS107': self.st[name] = [0, 0]
            if chip == '74189': self.st[name] = [[0] * 4 for _ in range(16)]
        self.inputs = {}

    def g(self, n):
        n = net(n)
        if n is None: return 0
        if n in self.inputs: return self.inputs[n]
        return self.v.get(n, 0)

    def settle(self):
        for _ in range(60):
            drv = {}
            def put(n, val):
                if n is None: return
                n = net(n)
                drv.setdefault(n, []).append(val)
            for name, (chip, c) in N.items():
                gp = lambda p: self.g(c.get(p))
                if chip in ('7400', '7408', '7486'):
                    f = {'7400': lambda a, b: 1 - (a & b), '7408': lambda a, b: a & b, '7486': lambda a, b: a ^ b}[chip]
                    for a, b, y in ((1, 2, 3), (4, 5, 6), (9, 10, 8), (12, 13, 11)):
                        put(c.get(y), f(gp(a), gp(b)))
                elif chip == '7404':
                    for a, y in ((1, 2), (3, 4), (5, 6), (9, 8), (11, 10), (13, 12)):
                        put(c.get(y), 1 - gp(a))
                elif chip == '7410':
                    for a, b, cc, y in ((1, 2, 13, 12), (3, 4, 5, 6), (9, 10, 11, 8)):
                        put(c.get(y), 1 - (gp(a) & gp(b) & gp(cc)))
                elif chip == '7420':
                    for a, b, cc, d, y in ((1, 2, 4, 5, 6), (9, 10, 12, 13, 8)):
                        put(c.get(y), 1 - (gp(a) & gp(b) & gp(cc) & gp(d)))
                elif chip == '74LS83':
                    A = gp(1) * 8 + gp(3) * 4 + gp(8) * 2 + gp(10)
                    B = gp(16) * 8 + gp(4) * 4 + gp(7) * 2 + gp(11)
                    r = A + B + gp(13)
                    for p, bit in ((15, 3), (2, 2), (6, 1), (9, 0), (14, 4)):
                        put(c.get(p), (r >> bit) & 1)
                elif chip == '74LS126':
                    for a, oe, y in ((2, 1, 3), (5, 4, 6), (9, 10, 8), (12, 13, 11)):
                        if gp(oe): put(c.get(y), gp(a))
                elif chip == '74LS157':
                    for a, b, y in ((2, 3, 4), (5, 6, 7), (11, 10, 9), (14, 13, 12)):
                        put(c.get(y), 0 if gp(15) else (gp(b) if gp(1) else gp(a)))
                elif chip == '74LS173':
                    q = self.st[name]
                    if not (gp(1) or gp(2)):
                        for p, i in ((3, 0), (4, 1), (5, 2), (6, 3)): put(c.get(p), q[i])
                elif chip == '74LS107':
                    q = self.st[name]
                    put(c.get(3), q[0]); put(c.get(2), 1 - q[0]); put(c.get(5), q[1]); put(c.get(6), 1 - q[1])
                elif chip == '74189':
                    a = gp(13) * 8 + gp(14) * 4 + gp(15) * 2 + gp(1)
                    if gp(2) == 0 and gp(3) == 1:
                        m = self.st[name][a]
                        for p, i in ((5, 0), (7, 1), (9, 2), (11, 3)): put(c.get(p), 1 - m[i])
            new = {GND: 0, VCC: 1}
            conf = []
            for n, vals in drv.items():
                if len(set(vals)) > 1:
                    conf.append((n, vals))
                new[n] = vals[0]
            if new == self.v:
                if conf and self.g('s2_run') == 1:   # en PROG el libro deja RAM y PC en el bus a la vez
                    raise RuntimeError(f'conflicto en el bus: {conf}')
                return
            self.v = new
        raise RuntimeError('no converge')

    def edges(self):
        """aplica flancos y CLR asincronos; devuelve True si algo cambio"""
        changed = False
        for name, (chip, c) in N.items():
            gp = lambda p: self.g(c.get(p))
            if chip == '74LS173':
                key = (name, 7); clk = gp(7); old = self.prev.get(key, clk); self.prev[key] = clk
                if gp(15):
                    if self.st[name] != [0, 0, 0, 0]: self.st[name] = [0, 0, 0, 0]; changed = True
                elif old == 0 and clk == 1 and gp(9) == 0 and gp(10) == 0:
                    self.st[name] = [gp(14), gp(13), gp(12), gp(11)]; changed = True
            elif chip == '74LS107':
                for i, (j, k, ck, r) in enumerate(((1, 4, 12, 13), (8, 11, 9, 10))):
                    key = (name, ck); clk = gp(ck); old = self.prev.get(key, clk); self.prev[key] = clk
                    q = self.st[name]
                    if gp(r) == 0:
                        if q[i]: q[i] = 0; changed = True
                    elif old == 1 and clk == 0:
                        J, K = gp(j), gp(k)
                        nq = (1 - q[i]) if (J and K) else (1 if J else (0 if K else q[i]))
                        if nq != q[i]: q[i] = nq; changed = True
            elif chip == '74189':
                key = (name, 3); we = gp(3); old = self.prev.get(key, we); self.prev[key] = we
                if old == 0 and we == 1 and gp(2) == 0:
                    a = gp(13) * 8 + gp(14) * 4 + gp(15) * 2 + gp(1)
                    self.st[name][a] = [gp(4), gp(6), gp(10), gp(12)]; changed = True
        return changed

    def step(self, **inp):
        self.inputs.update(inp)
        for _ in range(20):
            self.settle()
            # flancos en cascada (contador de rizo del PC)
            pre = dict(self.prev)
            if not self.edges():
                self.settle(); return
        raise RuntimeError('flancos sin fin')

    def bus(self, base, n):
        return sum(self.g(f'{base}[{i}]') << i for i in range(n))

def simulate():
    PROG = [0x09, 0x1A, 0x1B, 0x2C, 0xE0, 0xF0, 0xFF, 0xFF, 0xFF, 0x10, 0x14, 0x18, 0x04, 0xFF, 0xFF, 0xFF]
    s = Sim()
    base = {'clk_raw': 0, 'CLR': 1, 's2_run': 0, 's4_we_n': 1}
    for i in range(4): base[f's1_a[{i}]'] = 0
    for i in range(8): base[f's3_d[{i}]'] = 0
    s.step(**base)
    # programar como lo haria el operador (S1 direccion, S3 dato complementado, S4 escribir)
    for a, d in enumerate(PROG):
        inp = {f's1_a[{i}]': (a >> i) & 1 for i in range(4)}
        inp.update({f's3_d[{i}]': ((~d) >> i) & 1 for i in range(8)})
        s.step(**inp); s.step(s4_we_n=0); s.step(s4_we_n=1)
    s.step(s2_run=1)
    s.step(CLR=0)
    CON_ORDER = ['CP', 'EP', 'LM_n', 'CE_n', 'LI_n', 'EI_n', 'LA_n', 'EA', 'SU', 'EU', 'LB_n', 'LO_n']
    log = []
    outs = []
    for cyc in range(60):
        if s.g('HLT_n') == 0: break
        t = [k + 1 for k in range(6) if s.g(T(k + 1))]
        con = sum(s.g(n) << (11 - i) for i, n in enumerate(CON_ORDER))
        log.append((cyc, s.bus('pc', 4), t, s.bus('ir', 8), con))
        s.step(clk_raw=1)          # flanco positivo: cargan registros
        if s.g('LO_n') == 0 or True:
            outs.append(s.bus('out_reg', 8))
        s.step(clk_raw=0)          # flanco negativo: avanza el anillo
    return log, s

if __name__ == '__main__':
    pass

# ============================================================= ejecutar
log, sim = simulate()
expected = {('LDA', 4): 0x1A3, ('LDA', 5): 0x2C3, ('LDA', 6): 0x3E3, ('ADD', 4): 0x1A3, ('ADD', 5): 0x2E1,
            ('ADD', 6): 0x3C7, ('SUB', 4): 0x1A3, ('SUB', 5): 0x2E1, ('SUB', 6): 0x3CF, ('OUT', 4): 0x3F2,
            ('OUT', 5): 0x3E3, ('OUT', 6): 0x3E3}
names = {0: 'LDA', 1: 'ADD', 2: 'SUB', 14: 'OUT', 15: 'HLT'}
errors = 0
for cyc, pc, t, ir, con in log:
    tt = t[0] if len(t) == 1 else None
    if tt is None:
        print('ERROR anillo', t); errors += 1; continue
    exp = {1: 0x5E3, 2: 0xBE3, 3: 0x263}.get(tt)
    if exp is None:
        exp = expected.get((names.get(ir >> 4), tt))
    flag = '' if exp is None or exp == con else f'  <-- esperado {exp:03X}'
    if flag: errors += 1
    print(f'ciclo {cyc:2d}  PC={pc:X}  T{tt}  IR={ir:02X}  CON={con:03X}{flag}')
print('HLT_n =', sim.g('HLT_n'), ' OUT =', hex(sim.bus('out_reg', 8)), ' A =', hex(sim.bus('acc', 8)))
ok = errors == 0 and sim.bus('out_reg', 8) == 0x38 and sim.g('HLT_n') == 0
print('SIMULACION', 'OK' if ok else 'CON ERRORES')
if not ok:
    sys.exit(1)

# ============================================================= generar VHDL de chips
for chip in LIB:
    vhdl_model(chip)
open(os.path.join(SRC, 'tie.vhd'), 'w').write("""-- Niveles fijos para entradas no usadas (equivale a +5 V y tierra del protoboard)
library ieee;
use ieee.std_logic_1164.all;

entity tie is
    port (gnd : out std_logic; vcc : out std_logic);
end entity;

architecture rtl of tie is
begin
    gnd <= '0';
    vcc <= '1';
end architecture;
""")

# ============================================================= esquematico del nucleo TTL
G.OUT = QD
sh = G.Sheet()
sh.note("SAP-1 con chips TTL  -  Malvino & Brown, Figs. 10-12 a 10-15.  Conexiones por nombre; "
        "Cn = numero de chip del libro. Cp = t_ring[1] (T2) y Ep = t_ring[0] (T1).", 700, 20)
cin = ['clk_raw', 'CLR', 's2_run', 's4_we_n', 's1_a[3..0]', 's3_d[7..0]']
cout = ['out_reg[7..0]', 'pc[3..0]', 't_ring[5..0]', 'ir[7..0]', 'acc[7..0]', 'HLT_n', 'LO_n', 'CLK']
for i, p in enumerate(cin):
    sh.pin_in(p, 40, 100 + 40 * i)
sh.block('tie', 40, 420, {'gnd': GND, 'vcc': VCC}, 'NIVELES')
groups = [
  ('CONTADOR DE PROGRAMA', ['C1', 'C2', 'C3']),
  ('MAR / RAM', ['C4', 'C5', 'S2', 'C6', 'C7']),
  ('REG. INSTRUCCION', ['C8', 'C9', 'C9X']),
  ('ACUMULADOR', ['C10', 'C11', 'C12', 'C13']),
  ('SUMADOR-RESTADOR', ['C14', 'C15', 'C16', 'C17', 'C18', 'C19']),
  ('REG. B / SALIDA', ['C20', 'C21', 'C22', 'C23', 'C27']),
  ('DECODIFICADOR / ANILLO', ['C31', 'C32', 'C33', 'C34', 'C35', 'C36', 'C37', 'C38']),
  ('MATRIZ DE CONTROL', ['C39', 'C40', 'C41', 'C42', 'C43', 'C44', 'C45', 'C46', 'C47', 'C48']),
]
x = 700
COLW = 560
for title, chips in groups:
    y = 100
    sh.note(title, x, 70)
    col_items = 0
    for cname in chips:
        chip, c = N[cname]
        e = ent(chip)
        nets = {}
        for pin, (pn, d) in LIB[chip]['pins'].items():
            nn = c.get(pin)
            if nn is not None:
                nets[port(pin, pn)] = net(nn)
        W_, H_ = G.sym_geom(e)[2:]
        if y + H_ > 2300:           # nueva subcolumna
            x += COLW; y = 100
        sh.block(e, x, y, nets, cname)
        y += H_ + 50
    x += COLW
outx = x + 200
for i, p in enumerate(cout):
    sh.pin_out(p, outx, 100 + 40 * i)
sh.save('sap1_ttl_core.bdf')
for chip in LIB:
    G.write_bsf(ent(chip))
G.write_bsf('tie')
G.E['sap1_ttl_core'] = [('clk_raw', 'in', 1), ('CLR', 'in', 1), ('s2_run', 'in', 1), ('s4_we_n', 'in', 1),
    ('s1_a', 'in', 4), ('s3_d', 'in', 8), ('out_reg', 'out', 8), ('pc', 'out', 4), ('t_ring', 'out', 6),
    ('ir', 'out', 8), ('acc', 'out', 8), ('HLT_n', 'out', 1), ('LO_n', 'out', 1), ('CLK', 'out', 1)]
G.write_bsf('sap1_ttl_core')

# ============================================================= top C5G (version TTL)
G.E['ttl_clock_gen'] = [('clk', 'in', 1), ('run', 'in', 1), ('auto', 'in', 1), ('fast', 'in', 1),
    ('step', 'in', 1), ('hlt_n', 'in', 1), ('clk_sap', 'out', 1)]
G.E['switch_panel'] = [('clk', 'in', 1), ('por', 'in', 1), ('run', 'in', 1), ('ram_we', 'in', 1),
    ('ram_waddr', 'in', 4), ('ram_wdata', 'in', 8), ('mon_addr', 'in', 4), ('ser_addr', 'in', 4),
    ('s1_a', 'out', 4), ('s3_d', 'out', 8), ('s2_run', 'out', 1), ('s4_we_n', 'out', 1),
    ('mon_data', 'out', 8), ('ser_data', 'out', 8)]
G.E['ttl_sync'] = [('clk', 'in', 1), ('clk_sap', 'in', 1), ('lo_n', 'in', 1), ('hlt_n', 'in', 1),
    ('out_ld', 'out', 1), ('halted', 'out', 1)]
for e in ('ttl_clock_gen', 'switch_panel', 'ttl_sync'):
    G.write_bsf(e)
top = G.Sheet()
top.note('SAP-1 TTL - Cyclone V GX Starter Kit. El nucleo sap1_ttl_core.bdf esta hecho con los chips 74xx del libro.', 760, 40)
tin = ['clock_50', 'sw[7..0]', 'pb[4..0]', 'rxd']
tout = ['ledr[7..0]', 'ledg[7..0]', 'hex0[6..0]', 'hex1[6..0]', 'hex2[6..0]', 'hex3[6..0]',
        'txd', 'lcd_rs', 'lcd_e', 'lcd_d[3..0]']
for i, p in enumerate(tin):
    top.pin_in(p, 40, 100 + 40 * i)
CK = 'clock_50'
cols = [
 [('buttons5', {'clk': CK, 'pb': 'pb[4..0]', 'lvl': 'pb_lvl[4..0]', 'pls': 'pb_pls[4..0]'}, 'BOTONES'),
  ('ttl_clock_gen', {'clk': CK, 'run': 'run', 'auto': 'auto', 'fast': 'fast', 'step': 'step',
                     'hlt_n': 'hlt_n', 'clk_sap': 'clk_sap'}, 'RELOJ_555_EQUIV'),
  ('ttl_sync', {'clk': CK, 'clk_sap': 'clk_sap', 'lo_n': 'lo_n', 'hlt_n': 'hlt_n',
                'out_ld': 'out_ld', 'halted': 'halted'}, 'SINCRONIZADOR'),
  ('uart_rx', {'clk': CK, 'rx': 'rxd', 'data': 'rx_byte[7..0]', 'valid': 'rx_valid'}, 'UART_RX'),
  ('fifo8', {'clk': CK, 'wr': 'rx_valid', 'din': 'rx_byte[7..0]', 'rd': 'fifo_rd',
             'dout': 'fifo_dout[7..0]', 'empty': 'fifo_empty'}, 'FIFO_RX'),
  ('uart_tx', {'clk': CK, 'data': 'tx_byte[7..0]', 'start': 'tx_start', 'busy': 'tx_busy', 'tx': 'txd'},
   'UART_TX')],
 [('panel_ctrl', {'clk': CK, 'sw': 'sw[7..0]', 'pb_lvl': 'pb_lvl[4..0]', 'pb_pls': 'pb_pls[4..0]',
             'c_run': 'c_run', 'c_fast': 'c_fast', 'c_step': 'c_step', 'c_stop': 'c_stop', 's_we': 's_we',
             's_waddr': 's_waddr[3..0]', 's_wdata': 's_wdata[7..0]', 'pc': 'pc[3..0]', 't_ring': 't_ring[5..0]',
             'halted': 'halted', 'out_reg': 'out_reg[7..0]', 'ir': 'ir[7..0]', 'mon_data': 'mon_data[7..0]',
             'clk_lvl': 'clk_sap', 'por': 'por', 'clr': 'clr', 'run': 'run', 'auto': 'auto', 'fast': 'fast',
             'step': 'step', 'hlt_ev': 'hlt_ev', 'ram_we': 'ram_we', 'ram_waddr': 'ram_waddr[3..0]',
             'ram_wdata': 'ram_wdata[7..0]', 'prog_addr': 'prog_addr[3..0]', 'led': 'ledr[7..0]',
             'd1': 'd1[4..0]', 'd2': 'd2[4..0]', 'd3': 'd3[4..0]', 'd4': 'd4[4..0]',
             'lcd_l1': 'lcd_l1[127..0]', 'lcd_l2': 'lcd_l2[127..0]'}, 'PANEL'),
  ('switch_panel', {'clk': CK, 'por': 'por', 'run': 'run', 'ram_we': 'ram_we', 'ram_waddr': 'ram_waddr[3..0]',
             'ram_wdata': 'ram_wdata[7..0]', 'mon_addr': 'prog_addr[3..0]', 'ser_addr': 's_raddr[3..0]',
             's1_a': 's1_a[3..0]', 's3_d': 's3_d[7..0]', 's2_run': 's2_run', 's4_we_n': 's4_we_n',
             'mon_data': 'mon_data[7..0]', 'ser_data': 'ser_data[7..0]'}, 'INTERRUPTORES_S1_S4')],
 [('sap1_ttl_core', {'clk_raw': 'clk_sap', 'CLR': 'clr', 's2_run': 's2_run', 's4_we_n': 's4_we_n',
             's1_a': 's1_a[3..0]', 's3_d': 's3_d[7..0]', 'out_reg': 'out_reg[7..0]', 'pc': 'pc[3..0]',
             't_ring': 't_ring[5..0]', 'ir': 'ir[7..0]', 'HLT_n': 'hlt_n', 'LO_n': 'lo_n'}, 'SAP1_TTL'),
  ('hex4_direct', {'d1': 'd1[4..0]', 'd2': 'd2[4..0]', 'd3': 'd3[4..0]', 'd4': 'd4[4..0]',
             'hex3': 'hex3[6..0]', 'hex2': 'hex2[6..0]', 'hex1': 'hex1[6..0]', 'hex0': 'hex0[6..0]'}, 'DISPLAYS_HEX'),
  ('status_leds', {'t_ring': 't_ring[5..0]', 'clk_lvl': 'clk_sap', 'halted': 'halted', 'ledg': 'ledg[7..0]'},
   'LEDS_ESTADO'),
  ('lcd_hd44780_4bit', {'clk': CK, 'rst': 'por', 'line1': 'lcd_l1[127..0]', 'line2': 'lcd_l2[127..0]',
             'lcd_rs': 'lcd_rs', 'lcd_e': 'lcd_e', 'lcd_d': 'lcd_d[3..0]'}, 'LCD_SHIELD')],
 [('serial_monitor', {'clk': CK, 'rst': 'por', 'rx_data': 'fifo_dout[7..0]', 'rx_empty': 'fifo_empty',
             'tx_busy': 'tx_busy', 'ram_rdata': 'ser_data[7..0]', 'out_event': 'out_ld',
             'out_value': 'out_reg[7..0]', 'hlt_event': 'hlt_ev', 'rx_rd': 'fifo_rd', 'tx_data': 'tx_byte[7..0]',
             'tx_start': 'tx_start', 'ram_we': 's_we', 'ram_waddr': 's_waddr[3..0]',
             'ram_wdata': 's_wdata[7..0]', 'ram_raddr': 's_raddr[3..0]', 'cmd_run': 'c_run',
             'cmd_fast': 'c_fast', 'cmd_step': 'c_step', 'cmd_stop': 'c_stop'}, 'MONITOR_PUTTY')],
]
G.place_grid(top, cols, 760, 100, 620)
for i, p in enumerate(tout):
    top.pin_out(p, 3660, 100 + 40 * i)
top.save('sap1_ttl_c5g_top.bdf')
print('archivos generados')
