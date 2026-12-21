-- tb_top.vhd : el medidor completo (medidor_top_amiba7) con lectura acelerada.
-- ACT_MS = 1 (la lectura se actualiza cada 1 ms) y TIMEOUT_MS = 10.
-- En la onda, l1 y l2 (radix ASCII) muestran el texto que va al LCD:
--   1) astable de 481 Hz  -> "F= 481.00 Hz" / "D= 66.6% ASTABLE"
--   2) la senal se detiene -> "SIN SENAL" / "REVISA CLK / HLT"
--   3) SEL = 1 y 5 pulsos  -> "MODO MANUAL" / "PULSOS= 5"
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_top is
end entity;

architecture sim of tb_top is
  signal CLK50  : std_logic := '0';
  signal PB1    : std_logic := '1';
  signal CLK_IN : std_logic := '0';
  signal SEL_IN : std_logic := '0';
  signal LED    : std_logic_vector(7 downto 0);
  signal SEG    : std_logic_vector(7 downto 0);
  signal AN     : std_logic_vector(3 downto 0);
  signal LCD_RS, LCD_RW, LCD_E : std_logic;
  signal LCD_D  : std_logic_vector(7 downto 0);
  signal fin    : boolean := false;
begin
  CLK50 <= not CLK50 after 10 ns when not fin else '0';

  dut : entity work.medidor_top_amiba7
    generic map (CLK_HZ => 50_000_000, ACT_MS => 1, TIMEOUT_MS => 10)
    port map (CLK50 => CLK50, PB1 => PB1, CLK_IN => CLK_IN, SEL_IN => SEL_IN,
              LED => LED, SEG => SEG, AN => AN,
              LCD_RS => LCD_RS, LCD_RW => LCD_RW, LCD_E => LCD_E, LCD_D => LCD_D);

  process
  begin
    wait for 1 us;
    PB1 <= '0';
    -- 1) AUTO: astable con RV1 = 0 (2079 us de periodo, 1386 us en alto)
    for k in 1 to 5 loop
      CLK_IN <= '1'; wait for 1386 us;
      CLK_IN <= '0'; wait for 693 us;
    end loop;
    CLK_IN <= '1'; wait for 1386 us;
    CLK_IN <= '0';
    report "AUTO: el LCD debe decir F= 481.00 Hz / D= 66.6% ASTABLE";
    -- 2) HLT: la senal se detiene
    wait for 13 ms;
    report "HLT: el LCD debe decir SIN SENAL / REVISA CLK / HLT";
    -- 3) MAN: SEL = 1 y cinco pulsaciones de SW1
    SEL_IN <= '1';
    wait for 1 ms;
    for k in 1 to 5 loop
      CLK_IN <= '1'; wait for 1 ms;
      CLK_IN <= '0'; wait for 1 ms;
    end loop;
    report "MAN: el LCD debe decir MODO MANUAL / PULSOS= 5";
    wait for 1 ms;
    fin <= true;
    wait;
  end process;
end architecture;
