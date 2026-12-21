#!/usr/bin/env python3
"""Genera simbolos .bsf y esquematicos .bdf (Quartus) para el SAP-1."""
import os, sys

OUT = sys.argv[1] if __name__ == '__main__' else '.'
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)

# ---------------------------------------------------------------- entidades
# (nombre_puerto, 'in'|'out', ancho)
E = {
 'program_counter': [('clk','in',1),('en_r','in',1),('clr','in',1),('cp','in',1),('pc_out','out',4)],
 'mar': [('clk','in',1),('en_r','in',1),('clr','in',1),('lm_n','in',1),('w_bus','in',8),('addr_out','out',4)],
 'ram16x8': [('clk','in',1),('addr','in',4),('prog_we','in',1),('prog_addr','in',4),('prog_din','in',8),
             ('mon_addr','in',4),('ser_addr','in',4),('dout','out',8),('mon_dout','out',8),('ser_dout','out',8)],
 'instruction_register': [('clk','in',1),('en_r','in',1),('clr','in',1),('li_n','in',1),('w_bus','in',8),
             ('opcode','out',4),('operand','out',4)],
 'controller_sequencer': [('clk','in',1),('en_f','in',1),('en_r','in',1),('clr','in',1),('opcode','in',4),
             ('con','out',12),('t_ring','out',6),('halt','out',1)],
 'register8': [('clk','in',1),('en_r','in',1),('clr','in',1),('load_n','in',1),('d','in',8),('q','out',8)],
 'adder_subtractor': [('a','in',8),('b','in',8),('su','in',1),('s','out',8)],
 'w_bus_mux': [('ep','in',1),('ce_n','in',1),('ei_n','in',1),('ea','in',1),('eu','in',1),('pc','in',4),
             ('ram_q','in',8),('operand','in',4),('acc','in',8),('alu','in',8),('w_bus','out',8)],
 'halt_gate': [('en_r','in',1),('halt','in',1),('lo_n','in',1),('en_r_g','out',1),('out_ld','out',1)],
 'sap1_core': [('clk','in',1),('clr','in',1),('en_r','in',1),('en_f','in',1),('prog_we','in',1),
             ('prog_addr','in',4),('prog_din','in',8),('mon_addr','in',4),('ser_addr','in',4),
             ('mon_data','out',8),('ser_data','out',8),('out_reg','out',8),('pc_val','out',4),
             ('acc_val','out',8),('b_val','out',8),('ir_val','out',8),('out_ld','out',1),
             ('w_bus_val','out',8),('t_ring','out',6),('halted','out',1)],
 'buttons5': [('clk','in',1),('pb','in',5),('lvl','out',5),('pls','out',5)],
 'clock_gen': [('clk','in',1),('run','in',1),('auto','in',1),('fast','in',1),('step','in',1),
             ('en_r','out',1),('en_f','out',1),('clk_lvl','out',1)],
 'uart_rx': [('clk','in',1),('rx','in',1),('data','out',8),('valid','out',1)],
 'uart_tx': [('clk','in',1),('data','in',8),('start','in',1),('busy','out',1),('tx','out',1)],
 'fifo8': [('clk','in',1),('wr','in',1),('din','in',8),('rd','in',1),('dout','out',8),('empty','out',1)],
 'serial_monitor': [('clk','in',1),('rst','in',1),('rx_data','in',8),('rx_empty','in',1),('tx_busy','in',1),
             ('ram_rdata','in',8),('out_event','in',1),('out_value','in',8),('hlt_event','in',1),
             ('rx_rd','out',1),('tx_data','out',8),('tx_start','out',1),('ram_we','out',1),
             ('ram_waddr','out',4),('ram_wdata','out',8),('ram_raddr','out',4),
             ('cmd_run','out',1),('cmd_fast','out',1),('cmd_step','out',1),('cmd_stop','out',1)],
 'display7seg': [('clk','in',1),('d1','in',5),('d2','in',5),('d3','in',5),('d4','in',5),('dp','in',4),
             ('seg','out',7),('dot','out',1),('anode','out',4)],
 'lcd_hd44780': [('clk','in',1),('rst','in',1),('line1','in',128),('line2','in',128),
             ('lcd_rs','out',1),('lcd_rw','out',1),('lcd_e','out',1),('lcd_d','out',8)],
 'lcd_hd44780_4bit': [('clk','in',1),('rst','in',1),('line1','in',128),('line2','in',128),
             ('lcd_rs','out',1),('lcd_e','out',1),('lcd_d','out',4)],
 'hex4_direct': [('d1','in',5),('d2','in',5),('d3','in',5),('d4','in',5),
             ('hex3','out',7),('hex2','out',7),('hex1','out',7),('hex0','out',7)],
 'status_leds': [('t_ring','in',6),('clk_lvl','in',1),('halted','in',1),('ledg','out',8)],
 'panel_ctrl': [('clk','in',1),('sw','in',8),('pb_lvl','in',5),('pb_pls','in',5),
             ('c_run','in',1),('c_fast','in',1),('c_step','in',1),('c_stop','in',1),
             ('s_we','in',1),('s_waddr','in',4),('s_wdata','in',8),('pc','in',4),('t_ring','in',6),
             ('halted','in',1),('out_reg','in',8),('ir','in',8),('mon_data','in',8),('clk_lvl','in',1),
             ('por','out',1),('clr','out',1),('run','out',1),('auto','out',1),('fast','out',1),
             ('step','out',1),('hlt_ev','out',1),('ram_we','out',1),('ram_waddr','out',4),
             ('ram_wdata','out',8),('prog_addr','out',4),('led','out',8),('d1','out',5),('d2','out',5),
             ('d3','out',5),('d4','out',5),('dps','out',4),('lcd_l1','out',128),('lcd_l2','out',128)],
}

def pname(n, w):
    return n if w == 1 else f"{n}[{w-1}..0]"

def tw(s):          # ancho aproximado de texto (Arial 8)
    return 7 * len(s) + 2

FONT = '(font "Arial" )'

# ---------------------------------------------------------------- simbolos
def sym_geom(ent):
    ports = E[ent]
    ins  = [p for p in ports if p[1] == 'in']
    outs = [p for p in ports if p[1] == 'out']
    li = max([tw(pname(n, w)) for n, _, w in ins] + [0])
    lo = max([tw(pname(n, w)) for n, _, w in outs] + [0])
    W = max(li + lo + 70, tw(ent) + 40, 160)
    W += W % 8
    H = 32 + 16 * max(len(ins), len(outs)) + 16
    return ins, outs, W, H

def sym_body(ent, inst):
    ins, outs, W, H = sym_geom(ent)
    L = []
    L.append(f'\t(text "{ent}" (rect 5 0 {5+tw(ent)} 12){FONT})')
    L.append(f'\t(text "{inst}" (rect 8 {H-16} {8+tw(inst)} {H-4}){FONT})')
    for i, (n, _, w) in enumerate(ins):
        y = 32 + 16 * i; s = pname(n, w); lw = 3 if w > 1 else 1
        L.append('\t(port')
        L.append(f'\t\t(pt 0 {y})')
        L.append('\t\t(input)')
        L.append(f'\t\t(text "{s}" (rect 0 0 {tw(s)} 12){FONT})')
        L.append(f'\t\t(text "{s}" (rect 21 {y-5} {21+tw(s)} {y+7}){FONT})')
        L.append(f'\t\t(line (pt 0 {y})(pt 16 {y})(line_width {lw}))')
        L.append('\t)')
    for i, (n, _, w) in enumerate(outs):
        y = 32 + 16 * i; s = pname(n, w); lw = 3 if w > 1 else 1
        L.append('\t(port')
        L.append(f'\t\t(pt {W} {y})')
        L.append('\t\t(output)')
        L.append(f'\t\t(text "{s}" (rect 0 0 {tw(s)} 12){FONT})')
        L.append(f'\t\t(text "{s}" (rect {W-21-tw(s)} {y-5} {W-21} {y+7}){FONT})')
        L.append(f'\t\t(line (pt {W} {y})(pt {W-16} {y})(line_width {lw}))')
        L.append('\t)')
    L.append('\t(drawing')
    L.append(f'\t\t(rectangle (rect 16 16 {W-16} {H-16})(line_width 1))')
    L.append('\t)')
    return L

HEADER_CMT = ('/*\nGenerado para el proyecto SAP-1 (Malvino & Brown, cap. 10).\n'
              'Las conexiones se hacen por NOMBRE: cables con la misma etiqueta estan unidos.\n*/\n')

def write_bsf(ent):
    ins, outs, W, H = sym_geom(ent)
    L = [HEADER_CMT + '(header "symbol" (version "1.1"))', '(symbol',
         f'\t(rect 16 16 {16+W} {16+H})'] + sym_body(ent, 'inst') + [')']
    open(os.path.join(OUT, ent + '.bsf'), 'w').write('\n'.join(L) + '\n')

# ---------------------------------------------------------------- esquematico
class Sheet:
    def __init__(self):
        self.items = []
        self.n = 0

    def stub(self, x1, x2, y, net, bus, label_left):
        lx = x1 + 4
        self.items += ['(connector',
                       f'\t(text "{net}" (rect {lx} {y-14} {lx+tw(net)} {y-2}){FONT})',
                       f'\t(pt {x1} {y})', f'\t(pt {x2} {y})'] + (['\t(bus)'] if bus else []) + [')']

    def block(self, ent, x, y, nets, title=None):
        """nets: dict puerto -> nombre de red"""
        self.n += 1
        inst = title or f'inst{self.n}'
        ins, outs, W, H = sym_geom(ent)
        L = ['(symbol', f'\t(rect {x} {y} {x+W} {y+H})'] + sym_body(ent, inst) + [')']
        self.items += L
        for i, (n, _, w) in enumerate(ins):
            net = nets.get(n)
            if net:
                py = y + 32 + 16 * i
                st = max(64, tw(net) + 12)
                self.stub(x - st, x, py, net, w > 1, True)
        for i, (n, _, w) in enumerate(outs):
            net = nets.get(n)
            if net:
                py = y + 32 + 16 * i
                st = max(64, tw(net) + 12)
                self.stub(x + W, x + W + st, py, net, w > 1, False)
        return W, H

    def pin_in(self, name, x, y):
        bus = '[' in name
        self.items += ['(pin', '\t(input)', f'\t(rect {x} {y} {x+168} {y+16})',
            f'\t(text "INPUT" (rect 125 0 153 10)(font "Arial" (font_size 6)))',
            f'\t(text "{name}" (rect 5 0 {5+tw(name)} 12){FONT})',
            '\t(pt 168 8)', '\t(drawing',
            '\t\t(line (pt 84 12)(pt 109 12)(line_width 1))',
            '\t\t(line (pt 84 4)(pt 109 4)(line_width 1))',
            '\t\t(line (pt 113 8)(pt 168 8)(line_width 1))',
            '\t\t(line (pt 84 12)(pt 84 4)(line_width 1))',
            '\t\t(line (pt 109 4)(pt 113 8)(line_width 1))',
            '\t\t(line (pt 109 12)(pt 113 8)(line_width 1))', '\t)',
            f'\t(text "VCC" (rect 128 7 148 17)(font "Arial" (font_size 6)))', ')']
        self.stub(x + 168, x + 168 + max(64, tw(name) + 12), y + 8, name, bus, False)

    def pin_out(self, name, x, y):
        bus = '[' in name
        self.items += ['(pin', '\t(output)', f'\t(rect {x} {y} {x+176} {y+16})',
            f'\t(text "OUTPUT" (rect 1 0 39 10)(font "Arial" (font_size 6)))',
            f'\t(text "{name}" (rect 90 0 {90+tw(name)} 12){FONT})',
            '\t(pt 0 8)', '\t(drawing',
            '\t\t(line (pt 0 8)(pt 52 8)(line_width 1))',
            '\t\t(line (pt 52 4)(pt 78 4)(line_width 1))',
            '\t\t(line (pt 52 12)(pt 78 12)(line_width 1))',
            '\t\t(line (pt 52 12)(pt 52 4)(line_width 1))',
            '\t\t(line (pt 78 4)(pt 82 8)(line_width 1))',
            '\t\t(line (pt 82 8)(pt 78 12)(line_width 1))', '\t)', ')']
        self.stub(x - max(64, tw(name) + 12), x, y + 8, name, bus, True)

    def note(self, txt, x, y):
        self.items += [f'(text "{txt}" (rect {x} {y} {x+tw(txt)} {y+12}){FONT})']

    def save(self, fname):
        open(os.path.join(OUT, fname), 'w').write(
            HEADER_CMT + '(header "graphic" (version "1.4"))\n' + '\n'.join(self.items) + '\n')


def place_grid(sh, blocks, x0, y0, col_w, row_gap=60):
    """blocks: lista de columnas; cada columna = lista de (ent, nets, titulo)"""
    x = x0
    for col in blocks:
        y = y0
        for ent, nets, title in col:
            W, H = sym_geom(ent)[2:]
            sh.block(ent, x, y, nets, title)
            y += H + row_gap
        x += col_w

def main():
    # ================================================================ sap1_core.bdf
    core = Sheet()
    core.note('SAP-1  -  Fig. 10-1 Malvino & Brown.  CON = Cp Ep Lm\' CE\' Li\' Ei\' La\' Ea Su Eu Lb\' Lo\' = con[11..0]', 700, 40)
    cin  = ['clk', 'clr', 'en_r', 'en_f', 'prog_we', 'prog_addr[3..0]', 'prog_din[7..0]',
            'mon_addr[3..0]', 'ser_addr[3..0]']
    cout = ['mon_data[7..0]', 'ser_data[7..0]', 'out_reg[7..0]', 'pc_val[3..0]', 'acc_val[7..0]',
            'b_val[7..0]', 'ir_val[7..0]', 'out_ld', 'w_bus_val[7..0]', 't_ring[5..0]', 'halted']
    for i, p in enumerate(cin):
        core.pin_in(p, 40, 100 + 40 * i)
    R = lambda ld, q: {'clk': 'clk', 'en_r': 'en_r_g', 'clr': 'clr', 'load_n': ld,
                       'd': 'w_bus_val[7..0]', 'q': q}
    cols = [
     [('program_counter', {'clk':'clk','en_r':'en_r_g','clr':'clr','cp':'con[11]','pc_out':'pc_val[3..0]'}, 'PC'),
      ('mar', {'clk':'clk','en_r':'en_r_g','clr':'clr','lm_n':'con[9]','w_bus':'w_bus_val[7..0]',
               'addr_out':'mar_q[3..0]'}, 'MAR'),
      ('ram16x8', {'clk':'clk','addr':'mar_q[3..0]','prog_we':'prog_we','prog_addr':'prog_addr[3..0]',
                   'prog_din':'prog_din[7..0]','mon_addr':'mon_addr[3..0]','ser_addr':'ser_addr[3..0]',
                   'dout':'ram_q[7..0]','mon_dout':'mon_data[7..0]','ser_dout':'ser_data[7..0]'}, 'RAM_16x8'),
      ('instruction_register', {'clk':'clk','en_r':'en_r_g','clr':'clr','li_n':'con[7]',
                   'w_bus':'w_bus_val[7..0]','opcode':'ir_val[7..4]','operand':'ir_val[3..0]'}, 'IR'),
      ('controller_sequencer', {'clk':'clk','en_f':'en_f','en_r':'en_r_g','clr':'clr',
                   'opcode':'ir_val[7..4]','con':'con[11..0]','t_ring':'t_ring[5..0]','halt':'halted'},
                   'CONTROLADOR_SECUENCIADOR')],
     [('w_bus_mux', {'ep':'con[10]','ce_n':'con[8]','ei_n':'con[6]','ea':'con[4]','eu':'con[2]',
                   'pc':'pc_val[3..0]','ram_q':'ram_q[7..0]','operand':'ir_val[3..0]',
                   'acc':'acc_val[7..0]','alu':'alu_s[7..0]','w_bus':'w_bus_val[7..0]'}, 'BUS_W'),
      ('register8', R('con[5]', 'acc_val[7..0]'), 'ACUMULADOR_A'),
      ('adder_subtractor', {'a':'acc_val[7..0]','b':'b_val[7..0]','su':'con[3]','s':'alu_s[7..0]'},
                   'SUMADOR_RESTADOR'),
      ('register8', R('con[1]', 'b_val[7..0]'), 'REGISTRO_B'),
      ('register8', R('con[0]', 'out_reg[7..0]'), 'REGISTRO_SALIDA'),
      ('halt_gate', {'en_r':'en_r','halt':'halted','lo_n':'con[0]','en_r_g':'en_r_g','out_ld':'out_ld'},
                   'COMPUERTA_HLT')],
    ]
    place_grid(core, cols, 700, 100, 560)
    for i, p in enumerate(cout):
        core.pin_out(p, 2100, 100 + 40 * i)
    core.save('sap1_core.bdf')

    # ================================================================ top C5G
    top = Sheet()
    top.note('SAP-1 - Cyclone V GX Starter Kit (5CGXFC5C6F27C7). pb[0]=CPU_RESET_n (CLR), pb[4..1]=KEY[3..0]. LCD Keypad Shield en el conector Arduino (4 bits).', 760, 40)
    tin  = ['clock_50', 'sw[7..0]', 'pb[4..0]', 'rxd']
    tout = ['ledr[7..0]', 'ledg[7..0]', 'hex0[6..0]', 'hex1[6..0]', 'hex2[6..0]', 'hex3[6..0]',
            'txd', 'lcd_rs', 'lcd_e', 'lcd_d[3..0]']
    for i, p in enumerate(tin):
        top.pin_in(p, 40, 100 + 40 * i)
    CK = 'clock_50'
    cols = [
     [('buttons5', {'clk':CK,'pb':'pb[4..0]','lvl':'pb_lvl[4..0]','pls':'pb_pls[4..0]'}, 'BOTONES'),
      ('clock_gen', {'clk':CK,'run':'run','auto':'auto','fast':'fast','step':'step',
                     'en_r':'en_r','en_f':'en_f','clk_lvl':'clk_lvl'}, 'RELOJ_SAP1'),
      ('uart_rx', {'clk':CK,'rx':'rxd','data':'rx_byte[7..0]','valid':'rx_valid'}, 'UART_RX'),
      ('fifo8', {'clk':CK,'wr':'rx_valid','din':'rx_byte[7..0]','rd':'fifo_rd',
                 'dout':'fifo_dout[7..0]','empty':'fifo_empty'}, 'FIFO_RX'),
      ('uart_tx', {'clk':CK,'data':'tx_byte[7..0]','start':'tx_start','busy':'tx_busy','tx':'txd'},
                 'UART_TX')],
     [('panel_ctrl', {'clk':CK,'sw':'sw[7..0]','pb_lvl':'pb_lvl[4..0]','pb_pls':'pb_pls[4..0]',
                 'c_run':'c_run','c_fast':'c_fast','c_step':'c_step','c_stop':'c_stop','s_we':'s_we',
                 's_waddr':'s_waddr[3..0]','s_wdata':'s_wdata[7..0]','pc':'pc[3..0]','t_ring':'t_ring[5..0]',
                 'halted':'halted','out_reg':'out_reg[7..0]','ir':'ir[7..0]','mon_data':'mon_data[7..0]',
                 'clk_lvl':'clk_lvl','por':'por','clr':'clr','run':'run','auto':'auto','fast':'fast',
                 'step':'step','hlt_ev':'hlt_ev','ram_we':'ram_we','ram_waddr':'ram_waddr[3..0]',
                 'ram_wdata':'ram_wdata[7..0]','prog_addr':'prog_addr[3..0]','led':'ledr[7..0]',
                 'd1':'d1[4..0]','d2':'d2[4..0]','d3':'d3[4..0]','d4':'d4[4..0]',
                 'lcd_l1':'lcd_l1[127..0]','lcd_l2':'lcd_l2[127..0]'}, 'PANEL')],
     [('sap1_core', {'clk':CK,'clr':'clr','en_r':'en_r','en_f':'en_f','prog_we':'ram_we',
                 'prog_addr':'ram_waddr[3..0]','prog_din':'ram_wdata[7..0]','mon_addr':'prog_addr[3..0]',
                 'ser_addr':'s_raddr[3..0]','mon_data':'mon_data[7..0]','ser_data':'ser_data[7..0]',
                 'out_reg':'out_reg[7..0]','pc_val':'pc[3..0]','acc_val':'acc[7..0]',
                 'ir_val':'ir[7..0]','out_ld':'out_ld','t_ring':'t_ring[5..0]',
                 'halted':'halted'}, 'SAP1'),
      ('hex4_direct', {'d1':'d1[4..0]','d2':'d2[4..0]','d3':'d3[4..0]','d4':'d4[4..0]',
                 'hex3':'hex3[6..0]','hex2':'hex2[6..0]','hex1':'hex1[6..0]','hex0':'hex0[6..0]'}, 'DISPLAYS_HEX'),
      ('status_leds', {'t_ring':'t_ring[5..0]','clk_lvl':'clk_lvl','halted':'halted','ledg':'ledg[7..0]'},
                 'LEDS_ESTADO'),
      ('lcd_hd44780_4bit', {'clk':CK,'rst':'por','line1':'lcd_l1[127..0]','line2':'lcd_l2[127..0]',
                 'lcd_rs':'lcd_rs','lcd_e':'lcd_e','lcd_d':'lcd_d[3..0]'}, 'LCD_SHIELD_4BITS')],
     [('serial_monitor', {'clk':CK,'rst':'por','rx_data':'fifo_dout[7..0]','rx_empty':'fifo_empty',
                 'tx_busy':'tx_busy','ram_rdata':'ser_data[7..0]','out_event':'out_ld',
                 'out_value':'acc[7..0]','hlt_event':'hlt_ev','rx_rd':'fifo_rd','tx_data':'tx_byte[7..0]',
                 'tx_start':'tx_start','ram_we':'s_we','ram_waddr':'s_waddr[3..0]',
                 'ram_wdata':'s_wdata[7..0]','ram_raddr':'s_raddr[3..0]','cmd_run':'c_run',
                 'cmd_fast':'c_fast','cmd_step':'c_step','cmd_stop':'c_stop'}, 'MONITOR_PUTTY')],
    ]
    place_grid(top, cols, 760, 100, 620)
    for i, p in enumerate(tout):
        top.pin_out(p, 3660, 100 + 40 * i)
    top.save('sap1_c5g_top.bdf')

    for ent in E:
        write_bsf(ent)
    print('ok')


if __name__ == '__main__':
    main()
