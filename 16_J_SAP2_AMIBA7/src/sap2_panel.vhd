-- ============================================================================
-- SAP-2 : panel de control (modos, programacion manual, LEDs, displays, LCD)
--   pb(0) PB1 CLR (en PROG: direccion = 0800H)  | pb(1) PB2 paso / sig. direccion
--   pb(2) PB3 AUTO/PASO                          | pb(3) PB4 escribir (PROG)
--   pb(4) PB5 RUN/PROG
--   RUN : LEDs = OUT 03   displays = [T decena][T unidad][OUT3 alto][OUT3 bajo]
--         LCD  "PC0806 T04 ADD " / "A05 B0C C08 S0Z1"
--   PROG: LEDs = interruptores   displays = direccion (4 digitos)
--         LCD  "P0800 3E MVI   " / "SW:00000101 =05 "
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.sap2_pkg.all;

entity sap2_panel is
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
        pc         : in  std_logic_vector(15 downto 0);
        t          : in  std_logic_vector(4 downto 0);
        ir         : in  std_logic_vector(7 downto 0);
        a, b, c    : in  std_logic_vector(7 downto 0);
        s, z       : in  std_logic;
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

architecture rtl of sap2_panel is
    signal por_cnt   : unsigned(3 downto 0) := (others => '0');
    signal por_i     : std_logic := '1';
    signal pmode     : std_logic := '0';
    signal amode     : std_logic := '1';
    signal fmode     : std_logic := '0';
    signal paddr     : unsigned(15 downto 0) := x"0800";
    signal ser_clr   : std_logic := '0';
    signal c_step_d  : std_logic := '0';
    signal halted_d  : std_logic := '0';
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
                pmode <= '0'; amode <= '1'; fmode <= '0'; paddr <= x"0800";
            else
                if pb_pls(4) = '1' then
                    pmode <= not pmode;
                    paddr <= x"0800";
                end if;
                if pb_pls(2) = '1' and pmode = '0' then
                    amode <= not amode;
                    fmode <= '0';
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
    process (pmode, paddr, mem_q, sw, pc, t, ir, a, b, c, s, z, halted, out3, clk_lvl, amode)
        variable l1, l2 : lcd_line_t;
        variable tn     : natural;
        variable k      : natural;
        variable bcd    : std_logic_vector(11 downto 0);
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
            -- "P0800 3E MVI   "
            k := find_op(mem_q);
            l1(0) := ch('P');
            l1(1) := hex_ascii(pa(15 downto 12)); l1(2) := hex_ascii(pa(11 downto 8));
            l1(3) := hex_ascii(pa(7 downto 4));   l1(4) := hex_ascii(pa(3 downto 0));
            l1(6) := hex_ascii(mem_q(7 downto 4)); l1(7) := hex_ascii(mem_q(3 downto 0));
            for i in 1 to 4 loop
                l1(8 + i) := nm_char(k, i);
            end loop;
            -- "SW:00000101 =05 "
            l2(0) := ch('S'); l2(1) := ch('W'); l2(2) := ch(':');
            for i in 0 to 7 loop
                if sw(7 - i) = '1' then l2(3 + i) := ch('1'); else l2(3 + i) := ch('0'); end if;
            end loop;
            l2(12) := ch('='); l2(13) := hex_ascii(sw(7 downto 4)); l2(14) := hex_ascii(sw(3 downto 0));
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
            -- "PC0806 T04 ADD "
            k := find_op(ir);
            l1(0) := ch('P'); l1(1) := ch('C');
            l1(2) := hex_ascii(pc(15 downto 12)); l1(3) := hex_ascii(pc(11 downto 8));
            l1(4) := hex_ascii(pc(7 downto 4));   l1(5) := hex_ascii(pc(3 downto 0));
            l1(7) := ch('T');
            if halted = '1' then
                l1(8) := ch('-'); l1(9) := ch('-');
            else
                l1(8) := hex_ascii(std_logic_vector(to_unsigned(tn / 10, 4)));
                l1(9) := hex_ascii(std_logic_vector(to_unsigned(tn mod 10, 4)));
            end if;
            for i in 1 to 4 loop
                l1(10 + i) := nm_char(k, i);
            end loop;
            -- "A05 B0C C08 S0Z1"
            l2(0) := ch('A'); l2(1) := hex_ascii(a(7 downto 4)); l2(2) := hex_ascii(a(3 downto 0));
            l2(4) := ch('B'); l2(5) := hex_ascii(b(7 downto 4)); l2(6) := hex_ascii(b(3 downto 0));
            l2(8) := ch('C'); l2(9) := hex_ascii(c(7 downto 4)); l2(10) := hex_ascii(c(3 downto 0));
            l2(12) := ch('S');
            if s = '1' then l2(13) := ch('1'); else l2(13) := ch('0'); end if;
            l2(14) := ch('Z');
            if z = '1' then l2(15) := ch('1'); else l2(15) := ch('0'); end if;
        end if;
        lcd_l1 <= pack_line(l1);
        lcd_l2 <= pack_line(l2);
    end process;
end architecture;
