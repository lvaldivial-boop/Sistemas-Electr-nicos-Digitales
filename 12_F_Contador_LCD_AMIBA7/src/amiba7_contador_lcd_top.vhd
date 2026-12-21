-- amiba7_contador_lcd_top.vhd : segundero con contador de 7 bits en la AMIBA 7, con LCD 16x2.
--   LED1..LED7 = conteo[0..6] en binario (LED1 = bit menos significativo)
--   LED8       = pulso del segundero (alto ~0.33 s de cada segundo), igual que en el proyecto sin LCD
--   LCD (P5)   : linea 1 "Segundero AMIBA7"; linea 2 "Cnt=057 b0111001" (decimal y binario)
--   PB1 = reset del conteo (activo en alto)     PB2 = reinicia el LCD (repite su inicializacion)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity amiba7_contador_lcd_top is
  generic (
    LIMIT     : natural := 49_999_999;     -- 50 MHz -> 1 s
    PULSE_BIT : natural := 25;
    RIPPLE    : boolean := false
  );
  port (
    CLK50  : in  std_logic;
    PB1    : in  std_logic;
    PB2    : in  std_logic;
    LED    : out std_logic_vector(7 downto 0);
    LCD_RS : out std_logic;
    LCD_RW : out std_logic;
    LCD_E  : out std_logic;
    LCD_D  : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of amiba7_contador_lcd_top is
  signal pulso   : std_logic;
  signal conteo  : std_logic_vector(6 downto 0);
  signal r1, r2  : std_logic := '0';                       -- sincronizador de PB1
  signal q1, q2  : std_logic := '0';                       -- sincronizador de PB2
  signal c1, c2  : std_logic_vector(6 downto 0) := (others => '0');   -- conteo sincronizado
  signal l1, l2  : std_logic_vector(127 downto 0);
  signal d4      : std_logic_vector(3 downto 0);
  signal lcd_rst_n : std_logic;

  -- cadena de 16 caracteres -> vector de 128 bits (el primer caracter en los bits 127..120)
  function txt(s : string(1 to 16)) return std_logic_vector is
    variable r : std_logic_vector(127 downto 0);
  begin
    for i in 0 to 15 loop
      r(127 - 8*i downto 120 - 8*i) := std_logic_vector(to_unsigned(character'pos(s(i + 1)), 8));
    end loop;
    return r;
  end function;

  -- "Cnt=ddd bbbbbbb": decimal de 3 digitos y los 7 bits en binario
  function linea2(b : std_logic_vector(6 downto 0)) return std_logic_vector is
    variable s : string(1 to 16) := "Cnt=000 b0000000";
    variable v : integer;
  begin
    v := to_integer(unsigned(b));
    s(5) := character'val(48 + v / 100);
    s(6) := character'val(48 + (v / 10) mod 10);
    s(7) := character'val(48 + v mod 10);
    for i in 0 to 6 loop
      if b(6 - i) = '1' then s(10 + i) := '1'; else s(10 + i) := '0'; end if;
    end loop;
    return txt(s);
  end function;
begin
  process (CLK50)
  begin
    if rising_edge(CLK50) then
      r1 <= PB1; r2 <= r1;
      q1 <= PB2; q2 <= q1;
      c1 <= conteo; c2 <= c1;                              -- evita cruzar dominios si RIPPLE = true
    end if;
  end process;

  u_cnt : entity work.nuevo
    generic map (LIMIT => LIMIT, PULSE_BIT => PULSE_BIT, RIPPLE => RIPPLE)
    port map (clk => CLK50, rst => r2, pulso => pulso, conteo => conteo);

  l1 <= txt("Segundero AMIBA7");
  l2 <= linea2(c2);

  lcd_rst_n <= not q2;

  u_lcd : entity work.lcd_ctrl
    port map (clk => CLK50, rst_n => lcd_rst_n, linea1 => l1, linea2 => l2,
              lcd_rs => LCD_RS, lcd_e => LCD_E, lcd_d => d4);

  LCD_RW <= '0';                                           -- solo escritura
  LCD_D  <= d4 & "0000";                                   -- D7..D4 = d4 ; D3..D0 sin usar

  LED <= pulso & conteo;                                   -- igual que el proyecto sin LCD
end architecture;
