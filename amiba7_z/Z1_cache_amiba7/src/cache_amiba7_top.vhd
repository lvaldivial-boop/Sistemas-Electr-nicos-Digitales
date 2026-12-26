-- cache_amiba7_top.vhd  (Z.1, AMIBA 7 de INTESC, Spartan-7 xc7s25csga225-1)
-- PB1 = pb(0): reinicio mientras se oprime; al soltarlo corre el patron.
-- sw(1..0) = patron (SW8 y SW7)     sw(3..2) = que se muestra (SW6 y SW5):
--   00 aciertos   01 fallos   10 tasa de aciertos en %   11 ciclos totales
-- sw(7) = SW1: '1' muestra en hexadecimal, '0' en decimal.
-- LED8 = led(0): termino el recorrido.
-- Display de 4 digitos: el valor elegido. LCD 16x2: todos los resultados a la vez.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.lcd_texto_pkg.all;

entity cache_amiba7_top is
  port (
    clk_50 : in  std_logic;
    sw     : in  std_logic_vector(7 downto 0);
    pb     : in  std_logic_vector(4 downto 0);
    led    : out std_logic_vector(7 downto 0);
    seg    : out std_logic_vector(6 downto 0);
    dot    : out std_logic;
    an     : out std_logic_vector(3 downto 0);
    lcd_rs : out std_logic;
    lcd_rw : out std_logic;
    lcd_e  : out std_logic;
    lcd_d  : out std_logic_vector(7 downto 0)
  );
end entity cache_amiba7_top;

architecture rtl of cache_amiba7_top is
  signal rst : std_logic;
  signal h, m, c, valor : unsigned(15 downto 0);
  signal tasa : unsigned(23 downto 0);
  signal fin  : std_logic;
  signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
  signal puntos : std_logic_vector(3 downto 0);
  signal cero : std_logic;
  signal l1v, l2v : std_logic_vector(127 downto 0);
begin
  u_rst : entity work.boton_pulso
    port map (clk => clk_50, boton => pb(0), nivel => rst, pulso => open);

  u_sis : entity work.sistema_cache
    generic map (LAT => 8)
    port map (clk => clk_50, rst => rst, patron => sw(1 downto 0),
              aciertos => h, fallos => m, ciclos => c, listo => fin,
              dbg_ack => open, dbg_addr => open, dbg_data => open);

  tasa <= resize(h * to_unsigned(100, 8), 24);          -- aciertos*100/256

  with sw(3 downto 2) select
    valor <= h                          when "00",
             m                          when "01",
             resize(tasa(15 downto 8), 16) when "10",
             c                          when others;

  u_val : entity work.valor7seg
    port map (valor => valor, hex => sw(7), d1 => d1, d2 => d2, d3 => d3, d4 => d4);
  u_dsp : entity work.display7seg
    port map (clk => clk_50, d1 => d1, d2 => d2, d3 => d3, d4 => d4, dp => puntos,
              seg => seg, dot => dot, anode => an);

  puntos <= "0000";
  led <= "0000000" & fin;
  u_lcd : entity work.lcd_hd44780
    port map (clk => clk_50, rst => cero, line1 => l1v, line2 => l2v,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);
  cero <= '0';                 -- la LCD no se reinicia con PB1

  -- LCD:  linea 1 "CACHE P0  T:075%"   linea 2 "A192 F064 C01152"
  process (clk_50)
    variable a, b : lcd_line_t;
  begin
    if rising_edge(clk_50) then
      a := txt("CACHE P   T:   %");
      pon_dec(a, 7, resize(unsigned(sw(1 downto 0)), 16), 1);
      pon_dec(a, 12, resize(tasa(15 downto 8), 16), 3);
      b := txt("A    F    C     ");
      pon_dec(b, 1, h, 3);  pon_dec(b, 6, m, 3);  pon_dec(b, 11, c, 5);
      l1v <= pack_line(a);  l2v <= pack_line(b);
    end if;
  end process;
end architecture rtl;
