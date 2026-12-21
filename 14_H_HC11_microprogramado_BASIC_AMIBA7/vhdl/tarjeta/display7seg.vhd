-- ==========================================================================
--  display7seg.vhd
--  Multiplexa 8 displays de 7 segmentos mostrando 8 dígitos hexadecimales.
--  valor(31..28) aparece en el dígito 7 (izquierda) y valor(3..0) en el 0.
--  seg = (dp, g, f, e, d, c, b, a).  Polaridades configurables (la Amiba 2
--  usa displays de ánodo común con transistores PNP: ambos activos en bajo).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display7seg is
  generic (
    SEG_ACTIVO_BAJO : boolean := true;
    AN_ACTIVO_BAJO  : boolean := true
  );
  port (
    clk   : in  std_logic;
    valor : in  std_logic_vector(31 downto 0);
    puntos: in  std_logic_vector(7 downto 0);
    seg   : out std_logic_vector(7 downto 0);
    an    : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of display7seg is
  signal cuenta : unsigned(17 downto 0) := (others => '0');
  signal digito : integer range 0 to 7;
  signal nib    : std_logic_vector(3 downto 0);
  signal s, a   : std_logic_vector(7 downto 0);
begin
  process (clk)
  begin
    if rising_edge(clk) then
      cuenta <= cuenta + 1;
    end if;
  end process;

  digito <= to_integer(cuenta(17 downto 15));      -- ~190 Hz por dígito
  with digito select
    nib <= valor(3 downto 0)   when 0,
           valor(7 downto 4)   when 1,
           valor(11 downto 8)  when 2,
           valor(15 downto 12) when 3,
           valor(19 downto 16) when 4,
           valor(23 downto 20) when 5,
           valor(27 downto 24) when 6,
           valor(31 downto 28) when others;

  process (nib)
  begin
    case nib is                    --  gfedcba
      when x"0" => s(6 downto 0) <= "0111111";
      when x"1" => s(6 downto 0) <= "0000110";
      when x"2" => s(6 downto 0) <= "1011011";
      when x"3" => s(6 downto 0) <= "1001111";
      when x"4" => s(6 downto 0) <= "1100110";
      when x"5" => s(6 downto 0) <= "1101101";
      when x"6" => s(6 downto 0) <= "1111101";
      when x"7" => s(6 downto 0) <= "0000111";
      when x"8" => s(6 downto 0) <= "1111111";
      when x"9" => s(6 downto 0) <= "1101111";
      when x"A" => s(6 downto 0) <= "1110111";
      when x"B" => s(6 downto 0) <= "1111100";
      when x"C" => s(6 downto 0) <= "0111001";
      when x"D" => s(6 downto 0) <= "1011110";
      when x"E" => s(6 downto 0) <= "1111001";
      when others => s(6 downto 0) <= "1110001";   -- F
    end case;
  end process;
  s(7) <= puntos(digito);

  process (digito)
  begin
    a <= (others => '0');
    a(digito) <= '1';
  end process;

  seg <= not s when SEG_ACTIVO_BAJO else s;
  an  <= not a when AN_ACTIVO_BAJO  else a;
end architecture;
