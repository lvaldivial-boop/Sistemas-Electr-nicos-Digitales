-- medidor_top_amiba7.vhd : medidor de frecuencia para el modulo de reloj 555
-- armado en protoboard. Tarjeta AMIBA 7 (Spartan-7 XC7S25, 50 MHz).
--
--   CLK_IN (P1 pin 4, GPIO0) : CLK de la protoboard (U5 pin 8) a traves de un divisor
--   SEL_IN (P1 pin 5, GPIO1) : SEL de la protoboard (U3 pin 3) a traves de un divisor
--                              0 = astable (AUTO), 1 = manual
--   PB1                      : reset (reinicia el medidor y el LCD)
--   LCD (puerto P5)          : en AUTO, frecuencia y ciclo de trabajo;
--                              en MAN, numero de pulsos desde que se entro al modo
--   Display de 4 digitos     : frecuencia en Hz (AUTO) o pulsos (MAN), en decimal
--   LED1 = CLK, LED2 = SEL, LED3 = medicion valida, LED8 = latido
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity medidor_top_amiba7 is
  generic (
    CLK_HZ     : positive := 50_000_000;
    ACT_MS     : positive := 500;    -- cada cuanto se actualiza la lectura
    TIMEOUT_MS : positive := 3000    -- sin flancos en este tiempo = sin senal
  );
  port (
    CLK50  : in  std_logic;
    PB1    : in  std_logic;
    CLK_IN : in  std_logic;
    SEL_IN : in  std_logic;
    LED    : out std_logic_vector(7 downto 0);
    SEG    : out std_logic_vector(7 downto 0);
    AN     : out std_logic_vector(3 downto 0);
    LCD_RS : out std_logic;
    LCD_RW : out std_logic;
    LCD_E  : out std_logic;
    LCD_D  : out std_logic_vector(7 downto 0)   -- D0..D7 (solo se usan D4..D7)
  );
end entity;

architecture rtl of medidor_top_amiba7 is
  -- ---------- funciones de apoyo ----------
  function c(ch : character) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(character'pos(ch), 8));
  end function;

  -- digito BCD a ASCII; si 'blanco' es verdadero devuelve un espacio
  function dg(d : unsigned(3 downto 0); blanco : boolean) return std_logic_vector is
  begin
    if blanco then
      return x"20";
    else
      return std_logic_vector(resize(d, 8) + 16#30#);
    end if;
  end function;

  -- binario de 20 bits a 6 digitos BCD (doble dabble); entrada menor que 1 000 000
  function bin_bcd(b : unsigned(19 downto 0)) return unsigned is
    variable z : unsigned(43 downto 0) := (others => '0');
  begin
    z(19 downto 0) := b;
    for i in 0 to 19 loop
      for j in 0 to 5 loop
        if z(23 + 4*j downto 20 + 4*j) > 4 then
          z(23 + 4*j downto 20 + 4*j) := z(23 + 4*j downto 20 + 4*j) + 3;
        end if;
      end loop;
      z := z(42 downto 0) & '0';
    end loop;
    return z(43 downto 20);   -- d5 d4 d3 d2 d1 d0
  end function;

  constant T_ACT : positive := (CLK_HZ / 1000) * ACT_MS;

  signal rst0, rst             : std_logic := '1';
  signal sel0, sel1, sel_ant   : std_logic := '0';
  signal sig_s, sig_ant        : std_logic := '0';
  signal f_cent                : unsigned(19 downto 0);
  signal duty_dec              : unsigned(9 downto 0);
  signal sin_senal             : std_logic;
  signal nuevo                 : std_logic;
  signal cnt_act               : natural range 0 to T_ACT - 1 := 0;
  signal f_l                   : unsigned(19 downto 0) := (others => '0');  -- valores mostrados
  signal d_l                   : unsigned(9 downto 0) := (others => '0');
  signal sin_l                 : std_logic := '1';
  signal pulsos                : unsigned(15 downto 0) := (others => '0');
  signal bf, bd, bp            : unsigned(23 downto 0);
  signal l1, l2                : std_logic_vector(127 downto 0);
  signal rst_n                 : std_logic;
  signal d4                    : std_logic_vector(3 downto 0);
  signal latido                : unsigned(25 downto 0) := (others => '0');
  signal disp_val              : std_logic_vector(15 downto 0);
begin
  -- ---------- sincronizacion de PB1 y SEL ----------
  process(CLK50)
  begin
    if rising_edge(CLK50) then
      rst0 <= PB1; rst <= rst0;
      sel0 <= SEL_IN; sel1 <= sel0; sel_ant <= sel1;
      latido <= latido + 1;
    end if;
  end process;

  u_med : entity work.medidor_frecuencia
    generic map (CLK_HZ => CLK_HZ, TIMEOUT_MS => TIMEOUT_MS)
    port map (clk => CLK50, rst => rst, sig => CLK_IN, sig_s => sig_s,
              f_cent => f_cent, duty_dec => duty_dec, sin_senal => sin_senal, nuevo => nuevo);

  -- ---------- lectura estable cada ACT_MS y conteo de pulsos en modo manual ----------
  process(CLK50)
  begin
    if rising_edge(CLK50) then
      sig_ant <= sig_s;
      if rst = '1' then
        cnt_act <= 0;
        sin_l   <= '1';
        pulsos  <= (others => '0');
      else
        if cnt_act = T_ACT - 1 then
          cnt_act <= 0;
          f_l     <= f_cent;
          d_l     <= duty_dec;
          sin_l   <= sin_senal;
        else
          cnt_act <= cnt_act + 1;
        end if;
        if sel1 = '1' and sel_ant = '0' then
          pulsos <= (others => '0');          -- al entrar a modo manual
        elsif sig_s = '1' and sig_ant = '0' then
          pulsos <= pulsos + 1;
        end if;
      end if;
    end if;
  end process;

  bf <= bin_bcd(f_l);
  bd <= bin_bcd(resize(d_l, 20));
  bp <= bin_bcd(resize(pulsos, 20));

  -- ---------- texto del LCD ----------
  process(sel1, sin_l, bf, bd, bp)
    variable b5, b4, b3, b2 : boolean;
  begin
    if sel1 = '1' then
      -- "MODO MANUAL     " / "PULSOS= 12345   "
      l1 <= c('M') & c('O') & c('D') & c('O') & c(' ') & c('M') & c('A') & c('N') &
            c('U') & c('A') & c('L') & c(' ') & c(' ') & c(' ') & c(' ') & c(' ');
      b4 := bp(19 downto 16) = 0;
      b3 := b4 and bp(15 downto 12) = 0;
      b2 := b3 and bp(11 downto 8) = 0;
      l2 <= c('P') & c('U') & c('L') & c('S') & c('O') & c('S') & c('=') & c(' ') &
            dg(bp(19 downto 16), b4) & dg(bp(15 downto 12), b3) & dg(bp(11 downto 8), b2) &
            dg(bp(7 downto 4), b2 and bp(7 downto 4) = 0) & dg(bp(3 downto 0), false) &
            c(' ') & c(' ') & c(' ');
    elsif sin_l = '1' then
      -- "SIN SENAL       " / "REVISA CLK / HLT"
      l1 <= c('S') & c('I') & c('N') & c(' ') & c('S') & c('E') & c('N') & c('A') &
            c('L') & c(' ') & c(' ') & c(' ') & c(' ') & c(' ') & c(' ') & c(' ');
      l2 <= c('R') & c('E') & c('V') & c('I') & c('S') & c('A') & c(' ') & c('C') &
            c('L') & c('K') & c(' ') & c('/') & c(' ') & c('H') & c('L') & c('T');
    else
      -- "F= 481.23 Hz    " / "D= 66.7% ASTABLE"
      b5 := bf(23 downto 20) = 0;
      b4 := b5 and bf(19 downto 16) = 0;
      b3 := b4 and bf(15 downto 12) = 0;
      l1 <= c('F') & c('=') &
            dg(bf(23 downto 20), b5) & dg(bf(19 downto 16), b4) & dg(bf(15 downto 12), b3) &
            dg(bf(11 downto 8), false) & c('.') & dg(bf(7 downto 4), false) & dg(bf(3 downto 0), false) &
            c(' ') & c('H') & c('z') & c(' ') & c(' ') & c(' ') & c(' ');
      l2 <= c('D') & c('=') & c(' ') &
            dg(bd(11 downto 8), bd(11 downto 8) = 0) & dg(bd(7 downto 4), false) & c('.') &
            dg(bd(3 downto 0), false) & c('%') & c(' ') &
            c('A') & c('S') & c('T') & c('A') & c('B') & c('L') & c('E');
    end if;
  end process;

  rst_n <= not rst;
  u_lcd : entity work.lcd_ctrl
    port map (clk => CLK50, rst_n => rst_n, linea1 => l1, linea2 => l2,
              lcd_rs => LCD_RS, lcd_e => LCD_E, lcd_d => d4);
  LCD_RW <= '0';               -- solo escritura
  LCD_D  <= d4 & "0000";       -- D7..D4 = datos; D3..D0 no se usan

  -- ---------- display: Hz enteros en AUTO, pulsos en MAN ----------
  disp_val <= std_logic_vector(bp(15 downto 0)) when sel1 = '1' else
              std_logic_vector(bf(23 downto 8));
  u_disp : entity work.display_hex4
    generic map (CLK_HZ => CLK_HZ)
    port map (clk => CLK50, valor => disp_val, seg => SEG, an => AN);

  LED(0)          <= sig_s;
  LED(1)          <= sel1;
  LED(2)          <= not sin_l;
  LED(6 downto 3) <= (others => '0');
  LED(7)          <= latido(25);
end architecture;
