-- ============================================================================
-- SAP-1 en la tarjeta AMIBA 7 (INTESC, Spartan-7 XC7S25-1CSGA225, 50 MHz)
--   + Monitor serial para PuTTY (FT2232H canal 2, 115200 8N1)
--   + LCD 16x2 en el puerto P5
--   Mismos bloques que el esquematico de Quartus (quartus/sap1_cyclone_top.bdf)
--
-- CONTROLES:  SW1..SW8 dato | PB1 CLR | PB2 paso / sig. dir | PB3 AUTO/PASO
--             PB4 escribir (PROG) | PB5 RUN/PROG
-- PUTTY:      "0 LDA 9", "9 10", L, R, G, S, X, H
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

entity sap1_amiba7_top is
    generic (
        CLK_HZ  : natural := 50_000_000;
        CPU_HZ  : natural := 2;
        FAST_HZ : natural := 1000;
        BAUD    : natural := 115_200;
        DIAG_EN : boolean := false       -- true = diagnostico del serial manteniendo PB4 (joystick abajo) en RUN
    );
    port (
        clk_50  : in  std_logic;
        sw      : in  std_logic_vector(7 downto 0);  -- sw(7)=SW1 ... sw(0)=SW8
        pb      : in  std_logic_vector(4 downto 0);  -- pb(0)=PB1 ... pb(4)=PB5
        led     : out std_logic_vector(7 downto 0);
        seg     : out std_logic_vector(6 downto 0);
        dot     : out std_logic;
        an      : out std_logic_vector(3 downto 0);
        uart_rxd : in  std_logic;                    -- de la PC (FTDI TXD, pin R11)
        uart_txd : out std_logic;                    -- a la PC (FTDI RXD, pin N11)
        lcd_rs  : out std_logic;
        lcd_rw  : out std_logic;
        lcd_e   : out std_logic;
        lcd_d   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture structural of sap1_amiba7_top is
    signal pb_lvl, pb_pls : std_logic_vector(4 downto 0);
    signal por, clr, run, auto, fast, step, hlt_ev : std_logic;
    signal en_r, en_f, clk_lvl : std_logic;
    signal ram_we : std_logic;
    signal ram_waddr, prog_addr, pc, s_waddr, s_raddr : std_logic_vector(3 downto 0);
    signal ram_wdata, out_reg, acc, b_reg, ir, w_bus, mon_data, ser_data, s_wdata
           : std_logic_vector(7 downto 0);
    signal t_ring : std_logic_vector(5 downto 0);
    signal halted, out_ld : std_logic;
    signal rx_byte, fifo_dout, tx_byte : std_logic_vector(7 downto 0);
    signal rx_valid, fifo_empty, fifo_rd, tx_start, tx_busy, s_we : std_logic;
    signal c_run, c_fast, c_step, c_stop : std_logic;
    signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
    signal dps : std_logic_vector(3 downto 0);
    signal l1, l2 : std_logic_vector(127 downto 0);
    -- indicadores de actividad del puerto serial (punto de DP2 = RX, DP3 = TX)
    signal rx_s0, rx_s1 : std_logic := '1';
    signal rx_cnt, tx_cnt : natural range 0 to 2_500_000 := 0;     -- 50 ms
    signal dps_x : std_logic_vector(3 downto 0);
    signal tx_i : std_logic;
    -- diagnostico del serial (SW8 arriba en modo RUN)
    signal rx_bytes, rx_last, rx_edges : std_logic_vector(7 downto 0) := (others => '0');
    signal rx_s2 : std_logic := '1';
    signal rd_cnt : std_logic_vector(7 downto 0) := (others => '0');
    signal led_p : std_logic_vector(7 downto 0);
    signal d1_x, d2_x, d3_x, d4_x : std_logic_vector(4 downto 0);
    signal diag : std_logic;
    signal mon_rst : std_logic;
    -- prueba de ECO DEL RECEPTOR: con el interruptor F11 arriba (modo RUN) cada byte
    -- que entrega el receptor UART se devuelve tal cual por un segundo transmisor
    signal echo_test, tx2, tx2_busy, tx2_go : std_logic := '0';
    signal tx2_byte : std_logic_vector(7 downto 0) := (others => '0');
begin
    echo_test <= '0';     -- prueba de eco del receptor (ya verificada); poner sw(0) and run para usarla
    process (clk_50)
    begin
        if rising_edge(clk_50) then
            tx2_go <= '0';
            if rx_valid = '1' and tx2_busy = '0' then
                tx2_byte <= rx_byte;
                tx2_go   <= '1';
            end if;
        end if;
    end process;
    u_tx2 : entity work.uart_tx
        generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
        port map (clk => clk_50, data => tx2_byte, start => tx2_go, busy => tx2_busy, tx => tx2);

    mon_rst <= por or pb_pls(0);
    -- DIAGNOSTICO: mantener PB4 presionado en modo RUN
    --   displays = [bytes que entrego el receptor UART] [ultimo byte recibido]
    --   LEDs     = caracteres que el monitor leyo de la FIFO
    process (clk_50)
    begin
        if rising_edge(clk_50) then
            rx_s2 <= rx_s1;
            if rx_s2 = '1' and rx_s1 = '0' then
                rx_edges <= std_logic_vector(unsigned(rx_edges) + 1);
            end if;
            if fifo_rd = '1' then
                rd_cnt <= std_logic_vector(unsigned(rd_cnt) + 1);
            end if;
            if rx_valid = '1' then
                rx_bytes <= std_logic_vector(unsigned(rx_bytes) + 1);
                rx_last  <= rx_byte;
            end if;
        end if;
    end process;
    diag <= pb_lvl(3) and run when DIAG_EN else '0';
    d1_x <= '0' & rx_bytes(7 downto 4) when diag = '1' else d1;
    d2_x <= '0' & rx_bytes(3 downto 0) when diag = '1' else d2;
    d3_x <= '0' & rx_last(7 downto 4)  when diag = '1' else d3;
    d4_x <= '0' & rx_last(3 downto 0)  when diag = '1' else d4;
    led  <= rd_cnt when diag = '1' else led_p;

    process (clk_50)
    begin
        if rising_edge(clk_50) then
            rx_s0 <= uart_rxd;
            rx_s1 <= rx_s0;
            if rx_s1 = '0' then rx_cnt <= 2_500_000; elsif rx_cnt /= 0 then rx_cnt <= rx_cnt - 1; end if;
            if tx_i  = '0' then tx_cnt <= 2_500_000; elsif tx_cnt /= 0 then tx_cnt <= tx_cnt - 1; end if;
        end if;
    end process;
    dps_x <= dps(3) & bool_sl(rx_cnt /= 0) & bool_sl(tx_cnt /= 0) & dps(0);
    -- PRUEBA DE ECO DIRECTO: con el interruptor F11 arriba (modo RUN) la linea RX
    -- se reenvia tal cual a TX, sin pasar por el receptor UART.
    uart_txd <= tx2 when echo_test = '1' else tx_i;

    u_btn : entity work.buttons5
        generic map (CLK_HZ => CLK_HZ, ACTIVE_LOW => false)   -- Amiba7: '1' al presionar
        port map (clk => clk_50, pb => pb, lvl => pb_lvl, pls => pb_pls);

    u_panel : entity work.panel_ctrl
        port map (
            clk => clk_50, sw => sw, pb_lvl => pb_lvl, pb_pls => pb_pls,
            c_run => c_run, c_fast => c_fast, c_step => c_step, c_stop => c_stop,
            s_we => s_we, s_waddr => s_waddr, s_wdata => s_wdata,
            pc => pc, t_ring => t_ring, halted => halted, out_reg => out_reg,
            ir => ir, mon_data => mon_data, clk_lvl => clk_lvl,
            por => por, clr => clr, run => run, auto => auto, fast => fast,
            step => step, hlt_ev => hlt_ev,
            ram_we => ram_we, ram_waddr => ram_waddr, ram_wdata => ram_wdata,
            prog_addr => prog_addr, led => led_p,
            d1 => d1, d2 => d2, d3 => d3, d4 => d4, dps => dps,
            lcd_l1 => l1, lcd_l2 => l2);

    u_clk : entity work.clock_gen
        generic map (CLK_HZ => CLK_HZ, CPU_HZ => CPU_HZ, FAST_HZ => FAST_HZ)
        port map (clk => clk_50, run => run, auto => auto, fast => fast,
                  step => step, en_r => en_r, en_f => en_f, clk_lvl => clk_lvl);

    u_sap1 : entity work.sap1_core
        port map (
            clk => clk_50, clr => clr, en_r => en_r, en_f => en_f,
            prog_we => ram_we, prog_addr => ram_waddr, prog_din => ram_wdata,
            mon_addr => prog_addr, mon_data => mon_data,
            ser_addr => s_raddr, ser_data => ser_data,
            out_reg => out_reg, pc_val => pc, acc_val => acc, b_val => b_reg,
            ir_val => ir, out_ld => out_ld,
            w_bus_val => w_bus, t_ring => t_ring, halted => halted);

    u_rx : entity work.uart_rx
        generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
        port map (clk => clk_50, rx => rx_s1, data => rx_byte, valid => rx_valid);

    u_fifo : entity work.fifo8
        port map (clk => clk_50, wr => rx_valid, din => rx_byte,
                  rd => fifo_rd, dout => fifo_dout, empty => fifo_empty);

    u_tx : entity work.uart_tx
        generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
        port map (clk => clk_50, data => tx_byte, start => tx_start,
                  busy => tx_busy, tx => tx_i);

    u_mon : entity work.serial_monitor
        port map (
            clk => clk_50, rst => mon_rst,     -- PB1 (CLR) vuelve a mostrar la ayuda en PuTTY
            rx_data => fifo_dout, rx_empty => fifo_empty, rx_rd => fifo_rd,
            tx_data => tx_byte, tx_start => tx_start, tx_busy => tx_busy,
            ram_we => s_we, ram_waddr => s_waddr, ram_wdata => s_wdata,
            ram_raddr => s_raddr, ram_rdata => ser_data,
            cmd_run => c_run, cmd_fast => c_fast, cmd_step => c_step, cmd_stop => c_stop,
            out_event => out_ld, out_value => acc, hlt_event => hlt_ev);

    u_disp : entity work.display7seg
        port map (clk => clk_50, d1 => d1_x, d2 => d2_x, d3 => d3_x, d4 => d4_x, dp => dps_x,
                  seg => seg, dot => dot, anode => an);

    u_lcd : entity work.lcd_hd44780
        generic map (CLK_HZ => CLK_HZ)
        port map (clk => clk_50, rst => por, line1 => l1, line2 => l2,
                  lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);
end architecture;
