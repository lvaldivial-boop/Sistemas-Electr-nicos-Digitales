-- lcd_top.vhd : sesion 11 - LCD 16x2 (HD44780, 4 bits) en el header GPIO
-- Linea 1: texto fijo. Linea 2: estado de SW9..SW0 en binario (se actualiza en vivo).
-- KEY0 = reinicio del controlador (re-inicializa el LCD).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_top is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(3 downto 0);
    SW       : in  std_logic_vector(9 downto 0);
    LEDR     : out std_logic_vector(9 downto 0);
    LEDG     : out std_logic_vector(0 downto 0);
    LCD_RS   : out std_logic;
    LCD_E    : out std_logic;
    LCD_D    : out std_logic_vector(3 downto 0)   -- LCD_D[0]=D4 ... LCD_D[3]=D7
  );
end entity;

architecture rtl of lcd_top is
  signal l1, l2 : std_logic_vector(127 downto 0);
  signal sw_s1, sw_s2 : std_logic_vector(9 downto 0) := (others => '0');
  signal hb : unsigned(25 downto 0) := (others => '0');

  function c(ch : character) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned(character'pos(ch), 8));
  end function;
  function bit_ch(b : std_logic) return std_logic_vector is
  begin
    if b = '1' then return x"31"; else return x"30"; end if;
  end function;
begin
  -- sincronizar los switches (evita metaestabilidad)
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      sw_s1 <= SW;
      sw_s2 <= sw_s1;
    end if;
  end process;

  -- "Hola AMIBA 7    "
  l1 <= c('H') & c('o') & c('l') & c('a') & c(' ') & c('A') & c('M') & c('I') &
        c('B') & c('A') & c(' ') & c('7') & c(' ') & c(' ') & c(' ') & c(' ');

  -- "SW=" + 10 bits + 3 espacios
  l2 <= c('S') & c('W') & c('=') &
        bit_ch(sw_s2(9)) & bit_ch(sw_s2(8)) & bit_ch(sw_s2(7)) & bit_ch(sw_s2(6)) & bit_ch(sw_s2(5)) &
        bit_ch(sw_s2(4)) & bit_ch(sw_s2(3)) & bit_ch(sw_s2(2)) & bit_ch(sw_s2(1)) & bit_ch(sw_s2(0)) &
        c(' ') & c(' ') & c(' ');

  u_lcd : entity work.lcd_ctrl
    port map (clk => CLOCK_50, rst_n => KEY(0), linea1 => l1, linea2 => l2,
              lcd_rs => LCD_RS, lcd_e => LCD_E, lcd_d => LCD_D);

  LEDR <= SW;

  -- latido: LEDG0 parpadea (la FPGA esta configurada y el reloj corre)
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then hb <= hb + 1; end if;
  end process;
  LEDG(0) <= hb(25);
end architecture;
