-- ============================================================================
-- SAP-3 : panel de control (modos, programacion manual, LEDs, displays, LCD)
--   pb(0) PB1 CLR (en PROG: direccion = 0800H)  | pb(1) PB2 paso / sig. direccion
--   pb(2) PB3 AUTO/PASO                          | pb(3) PB4 vista del LCD (RUN)
--                                                |       escribir (PROG)
--   pb(4) PB5 RUN/PROG
--   RUN : LEDs = OUT 03   displays = [T decena][T unidad][OUT3 alto][OUT3 bajo]
--         LCD renglon 1  "0806T04 MOV A,M "  (PC, estado T, instruccion del IR)
--         LCD renglon 2  (PB4 cambia la vista)
--            vista 0  "A05 B0C C08 D00 "
--            vista 1  "E00 H12 L34 F45 "
--            vista 2  "SPE000 S0Z1P1C0 "
--   PROG: LEDs = interruptores   displays = direccion (4 digitos)
--         LCD  "0800:3E MVI  A  " / "SW:00000101 =05 "
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.sap3_pkg.all;

entity sap3_panel is
    port (
        clk        : in  std_logic;
        sw         : in  std_logic_vector(7 downto 0);
        pb_lvl     : in  std_logic_vector(4 downto 0);
        pb_pls     : in  std_logic_vector(4 downto 0);
        c_run      : in  std_logic;
        c_fast     : in  std_logic;
        c_step     : in  std_logic;
        c_stop     : in  std_logic;
        -- estado de la CPU
        pc, sp     : in  std_logic_vector(15 downto 0);
        t          : in  std_logic_vector(4 downto 0);
        ir         : in  std_logic_vector(7 downto 0);
        a, b, c, d, e, h, l, f : in std_logic_vector(7 downto 0);
        halted     : in  std_logic;
        out3       : in  std_logic_vector(7 downto 0);
        mem_q      : in  std_logic_vector(7 downto 0);   -- dato de la direccion de PROG
        clk_lvl    : in  std_logic;
        -- control
        por        : out std_logic;
        clr        : out std_logic;
        run        : out std_logic;
        auto       : out std_logic;
        fast       : out std_logic;
        step       : out std_logic;
        hlt_ev     : out std_logic;
        prog_mode  : out std_logic;
        prog_addr  : out std_logic_vector(15 downto 0);
        prog_we    : out std_logic;
        -- indicadores
        led        : out std_logic_vector(7 downto 0);
        d1, d2, d3, d4 : out std_logic_vector(4 downto 0);
        dps        : out std_logic_vector(3 downto 0);
        lcd_l1     : out std_logic_vector(127 downto 0);
        lcd_l2     : out std_logic_vector(127 downto 0)
    );
end entity;

architecture rtl of sap3_panel is
    signal por_cnt   : unsigned(3 downto 0) := (others => '0');
    signal por_i     : std_logic := '1';
    signal pmode     : std_logic := '0';
    signal amode     : std_logic := '1';
    signal fmode     : std_logic := '0';
    signal view      : natural range 0 to 2 := 0;
    signal paddr     : unsigned(15 downto 0) := x"0800";
    signal ser_clr   : std_logic := '0';
    signal c_step_d  : std_logic := '0';
    signal halted_d  : std_logic := '0';

    function bit_c (x : std_logic) return byte_t is
    begin
        if x = '1' then return ch('1'); end if;
        return ch('0');
    end function;

    -- mnemonico y operandos fijos de una instruccion en l(p .. p+8)
    -- "MOV A,M", "PUSH PSW", "LXI SP"
    procedure put_ins (variable l : inout lcd_line_t; p : in natural; op : in byte_t) is
        variable e : ins_t;
        variable q : natural;
    begin
        e := ins_of(op);
        if e.v = '0' then
            l(p) := ch('?'); l(p + 1) := ch('?'); l(p + 2) := ch('?');
        else
            for i in 1 to 4 loop
                l(p + i - 1) := ch(e.name(i));
            end loop;
            q := p + 5;
            for i in 1 to 3 loop
                if e.o1(i) /= ' ' and q <= 15 then
                    l(q) := ch(e.o1(i)); q := q + 1;
                end if;
            end loop;
            if e.o2 /= ' ' and q <= 14 then
                l(q) := ch(','); l(q + 1) := ch(e.o2);
            end if;
        end if;
    end procedure;

    procedure put_hex (variable l : inout lcd_line_t; p : in natural; v : in byte_t) is
    begin
        l(p) := hex_ascii(v(7 downto 4)); l(p + 1) := hex_ascii(v(3 downto 0));
    end procedure;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if por_cnt /= 15 then
                por_cnt <= por_cnt + 1;
                por_i   <= '1';
            else
                por_i <= '0';
            end if;
            halted_d <= halted;
            c_step_d <= c_step;

            ser_clr <= '0';
            if por_i = '1' then
                pmode <= '0'; amode <= '1'; fmode <= '0'; paddr <= x"0800"; view <= 0;
            else
                if pb_pls(4) = '1' then
                    pmode <= not pmode;
                    paddr <= x"0800";
                end if;
                if pb_pls(2) = '1' and pmode = '0' then
                    amode <= not amode;
                    fmode <= '0';
                end if;
                if pb_pls(3) = '1' and pmode = '0' then
                    if view = 2 then view <= 0; else view <= view + 1; end if;
                end if;
                if pmode = '1' then
                    if pb_pls(0) = '1' then
                        paddr <= x"0800";
                    elsif pb_pls(1) = '1' or pb_pls(3) = '1' then
                        paddr <= paddr + 1;
                    end if;
                end if;
                if c_run = '1' then
                    pmode <= '0'; amode <= '1'; fmode <= '0'; ser_clr <= '1';
                elsif c_fast = '1' then
                    pmode <= '0'; amode <= '1'; fmode <= '1'; ser_clr <= '1';
                elsif c_step = '1' then
                    pmode <= '0'; amode <= '0';
                elsif c_stop = '1' then
                    amode <= '0'; ser_clr <= '1';
                end if;
            end if;
        end if;
    end process;

    por       <= por_i;
    clr       <= por_i or (pb_lvl(0) and not pmode) or pmode or ser_clr;
    run       <= not pmode;
    auto      <= amode;
    fast      <= fmode;
    step      <= (pb_pls(1) and not pmode) or c_step_d;
    hlt_ev    <= halted and not halted_d;
    prog_mode <= pmode;
    prog_addr <= std_logic_vector(paddr);
    prog_we   <= pmode and pb_pls(3);

    -- LEDs, displays y LCD
    process (pmode, paddr, mem_q, sw, pc, sp, t, ir, a, b, c, d, e, h, l, f, halted, out3,
             clk_lvl, amode, view)
        variable l1, l2 : lcd_line_t;
        variable tn     : natural;
        variable pa     : std_logic_vector(15 downto 0);
    begin
        l1 := (others => x"20");
        l2 := (others => x"20");
        tn := to_integer(unsigned(t));
        if pmode = '1' then
            pa := std_logic_vector(paddr);
            led <= sw;
            d1  <= '0' & pa(15 downto 12);
            d2  <= '0' & pa(11 downto 8);
            d3  <= '0' & pa(7 downto 4);
            d4  <= '0' & pa(3 downto 0);
            dps <= "0000";
            -- "0800:3E MVI  A  "
            put_hex(l1, 0, pa(15 downto 8)); put_hex(l1, 2, pa(7 downto 0));
            l1(4) := ch(':');
            put_hex(l1, 5, mem_q);
            put_ins(l1, 8, mem_q);
            -- "SW:00000101 =05 "
            l2(0) := ch('S'); l2(1) := ch('W'); l2(2) := ch(':');
            for i in 0 to 7 loop
                l2(3 + i) := bit_c(sw(7 - i));
            end loop;
            l2(12) := ch('='); put_hex(l2, 13, sw);
        else
            led <= out3;
            if halted = '1' then
                d1 <= "10010";                                  -- H
                d2 <= "11111";                                  -- apagado
            else
                d1 <= std_logic_vector(to_unsigned(tn / 10, 5));
                d2 <= std_logic_vector(to_unsigned(tn mod 10, 5));
            end if;
            d3  <= '0' & out3(7 downto 4);
            d4  <= '0' & out3(3 downto 0);
            dps <= clk_lvl & "00" & amode;
            -- "0806T04 MOV A,M "
            put_hex(l1, 0, pc(15 downto 8)); put_hex(l1, 2, pc(7 downto 0));
            l1(4) := ch('T');
            if halted = '1' then
                l1(5) := ch('-'); l1(6) := ch('-');
            else
                l1(5) := hex_ascii(std_logic_vector(to_unsigned(tn / 10, 4)));
                l1(6) := hex_ascii(std_logic_vector(to_unsigned(tn mod 10, 4)));
            end if;
            put_ins(l1, 8, ir);
            case view is
                when 0 =>                                       -- "A05 B0C C08 D00 "
                    l2(0) := ch('A'); put_hex(l2, 1, a);
                    l2(4) := ch('B'); put_hex(l2, 5, b);
                    l2(8) := ch('C'); put_hex(l2, 9, c);
                    l2(12) := ch('D'); put_hex(l2, 13, d);
                when 1 =>                                       -- "E00 H12 L34 F45 "
                    l2(0) := ch('E'); put_hex(l2, 1, e);
                    l2(4) := ch('H'); put_hex(l2, 5, h);
                    l2(8) := ch('L'); put_hex(l2, 9, l);
                    l2(12) := ch('F'); put_hex(l2, 13, f);
                when others =>                                  -- "SPE000 S0Z1P1C0 "
                    l2(0) := ch('S'); l2(1) := ch('P');
                    put_hex(l2, 2, sp(15 downto 8)); put_hex(l2, 4, sp(7 downto 0));
                    l2(7) := ch('S');  l2(8)  := bit_c(f(7));
                    l2(9) := ch('Z');  l2(10) := bit_c(f(6));
                    l2(11) := ch('P'); l2(12) := bit_c(f(2));
                    l2(13) := ch('C'); l2(14) := bit_c(f(0));
            end case;
        end if;
        lcd_l1 <= pack_line(l1);
        lcd_l2 <= pack_line(l2);
    end process;
end architecture;
