-- ============================================================================
-- SAP-3 en la tarjeta AMIBA 7 (INTESC, Spartan-7 XC7S25-1CSGA225, 50 MHz)
--   Malvino & Brown, Digital Computer Electronics, cap. 12 (compatible 8085)
--   + monitor y ensamblador por PuTTY (FT2232H canal B, 115200 8N1)
--   + LCD 16x2 en P5, displays, LEDs y joystick (igual que el SAP-1)
--
-- CONTROLES:  SW1..SW8 dato / puerto IN 01 | PB1 CLR | PB2 paso / sig. direccion
--             PB3 AUTO/PASO | PB4 vista del LCD (RUN) / escribir (PROG)
--             PB5 RUN/PROG
-- PUTTY:      "0800 LXI SP,E000", "MOV A,M", L, D, R, G, S, X, V, H
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

entity sap3_amiba7_top is
    generic (
        CLK_HZ  : natural := 50_000_000;
        CPU_HZ  : natural := 2;           -- R: 2 estados T por segundo
        FAST_HZ : natural := 10_000;      -- G: 10 000 estados T por segundo
        BAUD    : natural := 115_200
    );
    port (
        clk_50   : in  std_logic;
        sw       : in  std_logic_vector(7 downto 0);
        pb       : in  std_logic_vector(4 downto 0);
        led      : out std_logic_vector(7 downto 0);
        seg      : out std_logic_vector(6 downto 0);
        dot      : out std_logic;
        an       : out std_logic_vector(3 downto 0);
        uart_rxd : in  std_logic;
        uart_txd : out std_logic;
        lcd_rs   : out std_logic;
        lcd_rw   : out std_logic;
        lcd_e    : out std_logic;
        lcd_d    : out std_logic_vector(7 downto 0)
    );
end entity;

architecture structural of sap3_amiba7_top is
    signal pb_lvl, pb_pls : std_logic_vector(4 downto 0);
    signal por, clr, run, auto, fast, step, hlt_ev : std_logic;
    signal en_r, en_f, clk_lvl : std_logic;
    signal prog_mode, prog_we : std_logic;
    signal prog_addr : std_logic_vector(15 downto 0);

    -- CPU
    signal cpu_addr, pc, sp, start_addr : std_logic_vector(15 downto 0);
    signal cpu_we : std_logic;
    signal cpu_din, ir, ra, rb, rc, rd, re, rh, rl, rf, out3, out4d : std_logic_vector(7 downto 0);
    signal t : std_logic_vector(4 downto 0);
    signal halted, out3_ev, out4_ev : std_logic;
    signal in2_data : std_logic_vector(7 downto 0);
    signal in2_empty, in2_rd : std_logic;

    -- memoria
    signal a_addr, b_addr : std_logic_vector(15 downto 0);
    signal a_we, b_we : std_logic;
    signal a_din, a_q, b_din, b_q : std_logic_vector(7 downto 0);

    -- serial
    signal rx_s0, rx_s1 : std_logic := '1';
    signal rx_byte, fifo_dout, tx_byte : std_logic_vector(7 downto 0);
    signal rx_valid, fifo_empty, fifo_rd, tx_start, tx_busy, tx_i : std_logic;
    signal c_run, c_fast, c_step, c_stop, mon_rst : std_logic;
    signal rx_cnt, tx_cnt : natural range 0 to 2_500_000 := 0;

    -- indicadores
    signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
    signal dps, dps_x : std_logic_vector(3 downto 0);
    signal l1, l2 : std_logic_vector(127 downto 0);
begin
    u_btn : entity work.buttons5
        generic map (CLK_HZ => CLK_HZ, ACTIVE_LOW => false)
        port map (clk => clk_50, pb => pb, lvl => pb_lvl, pls => pb_pls);

    u_clk : entity work.clock_gen
        generic map (CLK_HZ => CLK_HZ, CPU_HZ => CPU_HZ, FAST_HZ => FAST_HZ)
        port map (clk => clk_50, run => run, auto => auto, fast => fast,
                  step => step, en_r => en_r, en_f => en_f, clk_lvl => clk_lvl);

    u_panel : entity work.sap3_panel
        port map (
            clk => clk_50, sw => sw, pb_lvl => pb_lvl, pb_pls => pb_pls,
            c_run => c_run, c_fast => c_fast, c_step => c_step, c_stop => c_stop,
            pc => pc, sp => sp, t => t, ir => ir,
            a => ra, b => rb, c => rc, d => rd, e => re, h => rh, l => rl, f => rf,
            halted => halted, out3 => out3, mem_q => a_q, clk_lvl => clk_lvl,
            por => por, clr => clr, run => run, auto => auto, fast => fast, step => step,
            hlt_ev => hlt_ev, prog_mode => prog_mode, prog_addr => prog_addr, prog_we => prog_we,
            led => led, d1 => d1, d2 => d2, d3 => d3, d4 => d4, dps => dps,
            lcd_l1 => l1, lcd_l2 => l2);

    u_cpu : entity work.sap3_cpu
        port map (
            clk => clk_50, clr => clr, en => en_r, start_addr => start_addr, sw_in => sw,
            in2_data => in2_data, in2_empty => in2_empty, in2_rd => in2_rd,
            mem_addr => cpu_addr, mem_q => a_q, mem_we => cpu_we, mem_din => cpu_din,
            pc_o => pc, sp_o => sp, t_o => t, ir_o => ir,
            a_o => ra, b_o => rb, c_o => rc, d_o => rd, e_o => re, h_o => rh, l_o => rl,
            f_o => rf, halted => halted,
            out3 => out3, out3_ev => out3_ev, out4_ev => out4_ev, out4_data => out4d);

    -- puerto A de la memoria: la CPU, o el panel en modo PROG
    a_addr <= prog_addr when prog_mode = '1' else cpu_addr;
    a_we   <= prog_we   when prog_mode = '1' else cpu_we;
    a_din  <= sw        when prog_mode = '1' else cpu_din;

    u_mem : entity work.sap3_memory
        port map (clk => clk_50,
                  a_addr => a_addr, a_we => a_we, a_din => a_din, a_dout => a_q,
                  b_addr => b_addr, b_we => b_we, b_din => b_din, b_dout => b_q);

    -- ---------------------------------------------------------------- serial
    process (clk_50)
    begin
        if rising_edge(clk_50) then
            rx_s0 <= uart_rxd;
            rx_s1 <= rx_s0;
            if rx_s1 = '0' then rx_cnt <= 2_500_000; elsif rx_cnt /= 0 then rx_cnt <= rx_cnt - 1; end if;
            if tx_i  = '0' then tx_cnt <= 2_500_000; elsif tx_cnt /= 0 then tx_cnt <= tx_cnt - 1; end if;
        end if;
    end process;

    u_rx : entity work.uart_rx
        generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
        port map (clk => clk_50, rx => rx_s1, data => rx_byte, valid => rx_valid);

    u_fifo : entity work.fifo8
        port map (clk => clk_50, wr => rx_valid, din => rx_byte,
                  rd => fifo_rd, dout => fifo_dout, empty => fifo_empty);

    u_tx : entity work.uart_tx
        generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
        port map (clk => clk_50, data => tx_byte, start => tx_start, busy => tx_busy, tx => tx_i);
    uart_txd <= tx_i;

    mon_rst <= por or (pb_pls(0) and run);     -- PB1 en RUN vuelve a mostrar la ayuda

    u_mon : entity work.sap3_monitor
        port map (
            clk => clk_50, rst => mon_rst,
            rx_data => fifo_dout, rx_empty => fifo_empty, rx_rd => fifo_rd,
            tx_data => tx_byte, tx_start => tx_start, tx_busy => tx_busy,
            m_addr => b_addr, m_we => b_we, m_din => b_din, m_q => b_q,
            cmd_run => c_run, cmd_fast => c_fast, cmd_step => c_step, cmd_stop => c_stop,
            start_addr => start_addr,
            pc => pc, sp => sp, ra => ra, rb => rb, rc => rc, rd => rd, re => re,
            rh => rh, rl => rl, rf => rf,
            out3_ev => out3_ev, out3 => out3, out4_ev => out4_ev, out4 => out4d,
            hlt_ev => hlt_ev,
            in2_data => in2_data, in2_empty => in2_empty, in2_rd => in2_rd);

    -- ---------------------------------------------------------------- indicadores
    -- puntos: DP1 reloj, DP2 recepcion, DP3 transmision, DP4 automatico
    dps_x <= dps(3) & bool_sl(rx_cnt /= 0) & bool_sl(tx_cnt /= 0) & dps(0);

    u_disp : entity work.display7seg
        port map (clk => clk_50, d1 => d1, d2 => d2, d3 => d3, d4 => d4, dp => dps_x,
                  seg => seg, dot => dot, anode => an);

    u_lcd : entity work.lcd_hd44780
        generic map (CLK_HZ => CLK_HZ)
        port map (clk => clk_50, rst => por, line1 => l1, line2 => l2,
                  lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);
end architecture;
