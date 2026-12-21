-- lcd_top_amiba2.vhd : LCD 16x2 (HD44780, modo de 4 bits) en el puerto P3 de AMIBA 2 (Spartan-6 XC6SLX9)
-- Linea 1: "Hola Amiba 2". Linea 2: "SW=" + estado de S8..S1 en binario (se actualiza en vivo).
-- PB1 (pulsador) = reinicia el controlador (re-inicializa el LCD). LED verde D1..D8 = copia de los switches.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_top_amiba2 is
  port (
    clk    : in  std_logic;                      -- 50 MHz (pin E7)
    pb1    : in  std_logic;                      -- pulsador PB1, '1' al presionar
    sw     : in  std_logic_vector(7 downto 0);   -- sw(0)=S1 ... sw(7)=S8
    led_g  : out std_logic_vector(7 downto 0);   -- canal verde de D1..D8
    led_hb : out std_logic;                      -- canal rojo de D1 (latido)
    lcd_rs : out std_logic;
    lcd_rw : out std_logic;
    lcd_e  : out std_logic;
    lcd_d  : out std_logic_vector(7 downto 0)    -- D0..D7 del LCD (se usan D4..D7)
  );
end entity;

architecture rtl of lcd_top_amiba2 is
  signal l1, l2 : std_logic_vector(127 downto 0);
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal pb_s1, pb_s2 : std_logic := '0';
  signal rst_n : std_logic;
  signal d4    : std_logic_vector(3 downto 0);
  signal hb    : unsigned(25 downto 0) := (others => '0');

  function c(ch : character) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(character'pos(ch), 8));
  end function;
  function bit_ch(b : std_logic) return std_logic_vector is
  begin
    if b = '1' then return x"31"; else return x"30"; end if;
  end function;
begin
  -- sincronizar entradas (switches y pulsador)
  process(clk)
  begin
    if rising_edge(clk) then
      sw_s1 <= sw;  sw_s2 <= sw_s1;
      pb_s1 <= pb1; pb_s2 <= pb_s1;
    end if;
  end process;
  rst_n <= not pb_s2;

  -- "Hola Amiba 2    "
  l1 <= c('H') & c('o') & c('l') & c('a') & c(' ') & c('A') & c('m') & c('i') &
        c('b') & c('a') & c(' ') & c('2') & c(' ') & c(' ') & c(' ') & c(' ');

  -- "SW=" + 8 bits (S8..S1) + 5 espacios
  l2 <= c('S') & c('W') & c('=') &
        bit_ch(sw_s2(7)) & bit_ch(sw_s2(6)) & bit_ch(sw_s2(5)) & bit_ch(sw_s2(4)) &
        bit_ch(sw_s2(3)) & bit_ch(sw_s2(2)) & bit_ch(sw_s2(1)) & bit_ch(sw_s2(0)) &
        c(' ') & c(' ') & c(' ') & c(' ') & c(' ');

  u_lcd : entity work.lcd_ctrl
    port map (clk => clk, rst_n => rst_n, linea1 => l1, linea2 => l2,
              lcd_rs => lcd_rs, lcd_e => lcd_e, lcd_d => d4);

  lcd_rw <= '0';                      -- solo escritura
  lcd_d  <= d4 & "0000";              -- D7..D4 = datos, D3..D0 = 0 (no se usan en modo 4 bits)

  led_g <= sw;

  process(clk)
  begin
    if rising_edge(clk) then hb <= hb + 1; end if;
  end process;
  led_hb <= hb(25);
end architecture;
