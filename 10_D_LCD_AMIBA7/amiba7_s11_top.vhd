-- amiba7_s11_top.vhd : SESION 11 (LCD 16x2, HD44780) en la AMIBA 7, conector P5.
-- Modo de 4 bits: se usan D4..D7; RW se fuerza a '0' (solo escritura).
-- PB1 = reinicia el controlador. LED[7:1] = SW[7:1], LED[0] = latido (~0.75 s).
-- La linea 2 muestra SW9..SW0: en esta tarjeta SW9 y SW8 se muestran siempre en '0'.
library ieee;
use ieee.std_logic_1164.all;

entity amiba7_s11_top is
  port (
    CLK50  : in  std_logic;
    PB     : in  std_logic_vector(4 downto 0);
    SW     : in  std_logic_vector(7 downto 0);
    LED    : out std_logic_vector(7 downto 0);
    LCD_RS : out std_logic;
    LCD_RW : out std_logic;
    LCD_E  : out std_logic;
    LCD_D  : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of amiba7_s11_top is
  signal key  : std_logic_vector(3 downto 0);
  signal sw10 : std_logic_vector(9 downto 0);
  signal ledr : std_logic_vector(9 downto 0);
  signal ledg : std_logic_vector(0 downto 0);
  signal d4   : std_logic_vector(3 downto 0);
begin
  key  <= not PB(3 downto 0);
  sw10 <= "00" & SW;

  u : entity work.lcd_top
    port map (CLOCK_50 => CLK50, KEY => key, SW => sw10, LEDR => ledr,
              LEDG => ledg, LCD_RS => LCD_RS, LCD_E => LCD_E, LCD_D => d4);

  LCD_RW <= '0';
  LCD_D  <= d4 & "0000";            -- D7..D4 = d4(3..0) ; D3..D0 sin usar (a 0)
  LED    <= ledr(7 downto 1) & ledg(0);
end architecture;
