-- ============================================================================
-- Panel de control del SAP-1 (la "consola" de la computadora)
--   - Reset de encendido, modos RUN/PROG, reloj AUTO/PASO/RAPIDO
--   - Programacion manual de la RAM con switches y botones
--   - Mezcla de escritura de RAM (botones o PuTTY)
--   - Contenido de LEDs, displays de 7 segmentos y textos de la LCD
--
--   pb_lvl / pb_pls: botones ya sin rebote (bit0 = PB1 ... bit4 = PB5)
--     PB1 CLR | PB2 paso / sig. direccion | PB3 AUTO/PASO | PB4 escribir | PB5 RUN/PROG
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

entity panel_ctrl is
    port (
        clk       : in  std_logic;
        sw        : in  std_logic_vector(7 downto 0);
        pb_lvl    : in  std_logic_vector(4 downto 0);
        pb_pls    : in  std_logic_vector(4 downto 0);
        -- comandos de PuTTY
        c_run     : in  std_logic;
        c_fast    : in  std_logic;
        c_step    : in  std_logic;
        c_stop    : in  std_logic;
        s_we      : in  std_logic;
        s_waddr   : in  std_logic_vector(3 downto 0);
        s_wdata   : in  std_logic_vector(7 downto 0);
        -- estado de la CPU
        pc        : in  std_logic_vector(3 downto 0);
        t_ring    : in  std_logic_vector(5 downto 0);
        halted    : in  std_logic;
        out_reg   : in  std_logic_vector(7 downto 0);
        ir        : in  std_logic_vector(7 downto 0);
        mon_data  : in  std_logic_vector(7 downto 0);
        clk_lvl   : in  std_logic;
        -- control
        por       : out std_logic;
        clr       : out std_logic;
        run       : out std_logic;
        auto      : out std_logic;
        fast      : out std_logic;
        step      : out std_logic;
        hlt_ev    : out std_logic;
        ram_we    : out std_logic;
        ram_waddr : out std_logic_vector(3 downto 0);
        ram_wdata : out std_logic_vector(7 downto 0);
        prog_addr : out std_logic_vector(3 downto 0);
        -- indicadores
        led       : out std_logic_vector(7 downto 0);
        d1        : out std_logic_vector(4 downto 0);
        d2        : out std_logic_vector(4 downto 0);
        d3        : out std_logic_vector(4 downto 0);
        d4        : out std_logic_vector(4 downto 0);
        dps       : out std_logic_vector(3 downto 0);
        lcd_l1    : out std_logic_vector(127 downto 0);
        lcd_l2    : out std_logic_vector(127 downto 0)
    );
end entity;

architecture rtl of panel_ctrl is
    signal por_cnt   : unsigned(3 downto 0) := (others => '0');
    signal por_i     : std_logic := '1';
    signal prog_mode : std_logic := '0';
    signal auto_mode : std_logic := '1';
    signal fast_mode : std_logic := '0';
    signal paddr     : unsigned(3 downto 0) := (others => '0');
    signal ser_clr   : std_logic := '0';
    signal c_step_d  : std_logic := '0';
    signal halted_d  : std_logic := '0';
    signal t_num     : std_logic_vector(4 downto 0);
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
        end if;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            ser_clr <= '0';
            if por_i = '1' then
                prog_mode <= '0';
                auto_mode <= '1';
                fast_mode <= '0';
                paddr     <= (others => '0');
            else
                if pb_pls(4) = '1' then
                    prog_mode <= not prog_mode;
                    paddr     <= (others => '0');
                end if;
                if pb_pls(2) = '1' then
                    auto_mode <= not auto_mode;
                    fast_mode <= '0';
                end if;
                if prog_mode = '1' and (pb_pls(1) = '1' or pb_pls(3) = '1') then
                    paddr <= paddr + 1;
                end if;
                if c_run = '1' then
                    prog_mode <= '0'; auto_mode <= '1'; fast_mode <= '0'; ser_clr <= '1';
                elsif c_fast = '1' then
                    prog_mode <= '0'; auto_mode <= '1'; fast_mode <= '1'; ser_clr <= '1';
                elsif c_step = '1' then
                    prog_mode <= '0'; auto_mode <= '0';
                elsif c_stop = '1' then
                    auto_mode <= '0'; ser_clr <= '1';
                end if;
            end if;
        end if;
    end process;

    por       <= por_i;
    clr       <= por_i or pb_lvl(0) or prog_mode or ser_clr;
    run       <= not prog_mode;
    auto      <= auto_mode;
    fast      <= fast_mode;
    step      <= (pb_pls(1) and not prog_mode) or c_step_d;
    hlt_ev    <= halted and not halted_d;
    prog_addr <= std_logic_vector(paddr);

    ram_we    <= (prog_mode and pb_pls(3)) or s_we;
    ram_waddr <= s_waddr when s_we = '1' else std_logic_vector(paddr);
    ram_wdata <= s_wdata when s_we = '1' else sw;

    with t_ring select
        t_num <= "00001" when "000001",
                 "00010" when "000010",
                 "00011" when "000100",
                 "00100" when "001000",
                 "00101" when "010000",
                 "00110" when "100000",
                 "10011" when others;

    -- LEDs y displays
    process (prog_mode, paddr, mon_data, sw, pc, t_num, halted, out_reg, clk_lvl, auto_mode)
    begin
        if prog_mode = '1' then
            d1  <= '0' & std_logic_vector(paddr);
            d2  <= "10000";                              -- P
            d3  <= '0' & mon_data(7 downto 4);
            d4  <= '0' & mon_data(3 downto 0);
            dps <= "0000";
            led <= sw;
        else
            d1 <= '0' & pc;
            if halted = '1' then d2 <= "10010"; else d2 <= t_num; end if;
            d3  <= '0' & out_reg(7 downto 4);
            d4  <= '0' & out_reg(3 downto 0);
            dps <= clk_lvl & "00" & auto_mode;
            led <= out_reg;
        end if;
    end process;

    -- Textos de la LCD
    process (prog_mode, paddr, mon_data, sw, pc, t_num, halted, out_reg, ir, auto_mode, fast_mode)
        variable a, b : lcd_line_t;
        variable bcd  : std_logic_vector(11 downto 0);
        variable opc  : std_logic_vector(3 downto 0);
    begin
        a := (others => x"20");
        b := (others => x"20");
        if prog_mode = '1' then
            opc := mon_data(7 downto 4);
            a(0) := ch('P'); a(1) := ch('R'); a(2) := ch('O'); a(3) := ch('G');
            a(5) := hex_ascii(std_logic_vector(paddr)); a(6) := ch(':');
            a(7) := hex_ascii(mon_data(7 downto 4)); a(8) := hex_ascii(mon_data(3 downto 0));
            a(10) := mnem_char(opc, 0); a(11) := mnem_char(opc, 1); a(12) := mnem_char(opc, 2);
            if has_operand(opc) then a(14) := hex_ascii(mon_data(3 downto 0)); end if;
            b(0) := ch('S'); b(1) := ch('W'); b(2) := ch(':');
            for i in 0 to 7 loop
                if sw(7 - i) = '1' then b(3 + i) := ch('1'); else b(3 + i) := ch('0'); end if;
            end loop;
            b(12) := ch('='); b(13) := hex_ascii(sw(7 downto 4)); b(14) := hex_ascii(sw(3 downto 0));
        else
            opc := ir(7 downto 4);
            a(0) := ch('P'); a(1) := ch('C'); a(2) := ch(':'); a(3) := hex_ascii(pc);
            a(5) := ch('T');
            if halted = '1' then a(6) := ch('H'); else a(6) := hex_ascii(t_num(3 downto 0)); end if;
            a(8) := ch('I'); a(9) := ch('R'); a(10) := ch(':');
            a(11) := mnem_char(opc, 0); a(12) := mnem_char(opc, 1); a(13) := mnem_char(opc, 2);
            if has_operand(opc) then a(15) := hex_ascii(ir(3 downto 0)); end if;
            bcd := to_bcd(out_reg);
            b(0) := ch('O'); b(1) := ch('U'); b(2) := ch('T'); b(3) := ch('=');
            b(4) := hex_ascii(out_reg(7 downto 4)); b(5) := hex_ascii(out_reg(3 downto 0));
            b(6) := ch('h');
            b(8) := hex_ascii(bcd(11 downto 8)); b(9) := hex_ascii(bcd(7 downto 4));
            b(10) := hex_ascii(bcd(3 downto 0));
            if halted = '1' then
                b(12) := ch('H'); b(13) := ch('L'); b(14) := ch('T');
            elsif auto_mode = '0' then
                b(12) := ch('P'); b(13) := ch('A'); b(14) := ch('S');
            elsif fast_mode = '1' then
                b(12) := ch('R'); b(13) := ch('A'); b(14) := ch('P');
            else
                b(12) := ch('R'); b(13) := ch('U'); b(14) := ch('N');
            end if;
        end if;
        lcd_l1 <= pack_line(a);
        lcd_l2 <= pack_line(b);
    end process;
end architecture;
