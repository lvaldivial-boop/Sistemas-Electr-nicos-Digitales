-- ==========================================================================
--  computadora.vhd
--  Computadora completa ("proto_wire" del Apéndice B): microprocesador +
--  memoria externa + puertos de E/S.  Independiente de la tarjeta.
--
--  Mapa de memoria
--     $1000-$10FF   puertos de E/S (ver puertos_es.vhd)
--     resto         RAM de 2**MEM_BITS_DIR bytes repetida en todo el mapa
--                   (con 4 KB: $0000-$0FFF; los vectores $FFF2-$FFFF caen
--                   en $0FF2-$0FFF)
--  El LCD 2x16 (lcd_hd44780.vhd) es un periférico externo en $1010/$1011.
--  La SCI (sci.vhd, puerto serie hacia la PC) ocupa $102B-$102F.
--  CLK_HZ es la frecuencia de 'clk' (la usan el LCD y la SCI).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.programa_pkg.all;

entity computadora is
  generic (
    CLK_HZ : integer := 50000000;
    BAUD   : integer := 9600
  );
  port (
    clk      : in  std_logic;
    ce       : in  std_logic;
    rst      : in  std_logic;
    irq_n    : in  std_logic;
    xirq_n   : in  std_logic;
    switches : in  std_logic_vector(7 downto 0);
    leds     : out std_logic_vector(7 downto 0);
    dispb    : out std_logic_vector(7 downto 0);
    disph    : out std_logic_vector(7 downto 0);
    -- LCD 2x16 (puerto P5 de la AMIBA 7)
    lcd_rs   : out std_logic;
    lcd_rw   : out std_logic;
    lcd_e    : out std_logic;
    lcd_d    : out std_logic_vector(7 downto 0);
    -- puerto serie (canal B del FT2232 -> PuTTY)
    rxd      : in  std_logic := '1';
    txd      : out std_logic;
    -- depuración
    pc_o     : out std_logic_vector(15 downto 0);
    a_o, b_o : out std_logic_vector(7 downto 0);
    ccr_o    : out std_logic_vector(7 downto 0);
    up_o     : out std_logic_vector(11 downto 0);
    fin_instr: out std_logic
  );
end entity;

architecture estructural of computadora is
  signal dir, dir_sig : std_logic_vector(15 downto 0);
  signal d_cpu_sal    : std_logic_vector(7 downto 0);
  signal d_cpu_ent    : std_logic_vector(7 downto 0);
  signal d_ram, d_es  : std_logic_vector(7 downto 0);
  signal as_s, esc_s  : std_logic;
  signal sel_es       : std_logic;
  signal we_ram       : std_logic;
  signal en_lec       : std_logic;
  signal lcd_wr_cmd, lcd_wr_dat, lcd_ocupado : std_logic;
  signal d_sci        : std_logic_vector(7 downto 0);
  signal sci_mio      : std_logic;
begin
  u_cpu : entity work.cpu_hc11
    port map (clk => clk, ce => ce, rst => rst, irq_n => irq_n, xirq_n => xirq_n,
              dir => dir, dir_sig => dir_sig, dato_ent => d_cpu_ent, dato_sal => d_cpu_sal,
              as_o => as_s, esc_o => esc_s,
              pc_o => pc_o, a_o => a_o, b_o => b_o, x_o => open, y_o => open,
              sp_o => open, ccr_o => ccr_o, ir_o => open, up_o => up_o,
              fin_instr => fin_instr);

  -- decodificación de direcciones
  sel_es <= '1' when dir(15 downto 8) = x"10" else '0';
  we_ram <= ce and as_s and esc_s and not sel_es;
  en_lec <= ce or rst;

  u_mem : entity work.memoria_externa
    port map (clk => clk, we => we_ram,
              dir_esc => dir(MEM_BITS_DIR-1 downto 0), din => d_cpu_sal,
              en_lec => en_lec, dir_lec => dir_sig(MEM_BITS_DIR-1 downto 0),
              dout => d_ram);

  u_es : entity work.puertos_es
    port map (clk => clk, ce => ce, rst => rst, sel => sel_es, as_i => as_s, esc => esc_s,
              dir => dir(7 downto 0), din => d_cpu_sal, dout => d_es,
              porta => leds, portc => switches, dispb => dispb, disph => disph,
              lcd_wr_cmd => lcd_wr_cmd, lcd_wr_dat => lcd_wr_dat,
              lcd_ocupado => lcd_ocupado);

  u_lcd : entity work.lcd_hd44780
    generic map (CLK_HZ => CLK_HZ)
    port map (clk => clk, rst => rst, wr_cmd => lcd_wr_cmd, wr_dat => lcd_wr_dat,
              din => d_cpu_sal, ocupado => lcd_ocupado,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);

  u_sci : entity work.sci
    generic map (CLK_HZ => CLK_HZ, BAUD => BAUD)
    port map (clk => clk, ce => ce, rst => rst, sel => sel_es, as_i => as_s, esc => esc_s,
              dir => dir(7 downto 0), din => d_cpu_sal, dout => d_sci, mio => sci_mio,
              rxd => rxd, txd => txd);

  d_cpu_ent <= d_sci when sci_mio = '1' else
               d_es  when sel_es = '1'  else
               d_ram;
end architecture;
