-- display_hex4.vhd : muestra 'valor' en hexadecimal (o BCD) en el display de 4 digitos
-- de anodo comun de la AMIBA 7. Segmentos y anodos activos en bajo.
-- seg(0..6) = A..G, seg(7) = punto. an(3) = DP1 (izquierda) ... an(0) = DP4.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display_hex4 is
  generic (CLK_HZ : positive := 50_000_000);
  port (
    clk   : in  std_logic;
    valor : in  std_logic_vector(15 downto 0);
    seg   : out std_logic_vector(7 downto 0);
    an    : out std_logic_vector(3 downto 0)
  );
end entity;

architecture rtl of display_hex4 is
  function al_menos_1(n : natural) return positive is
  begin
    if n < 1 then
      return 1;
    else
      return n;
    end if;
  end function;

  constant T_DIG : positive := al_menos_1(CLK_HZ / 4000);   -- 250 us por digito
  signal cnt : natural range 0 to T_DIG - 1 := 0;
  signal dig : unsigned(1 downto 0) := (others => '0');
  signal nib : std_logic_vector(3 downto 0);
  signal pat : std_logic_vector(6 downto 0);                -- gfedcba, activo en alto
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if cnt = T_DIG - 1 then
        cnt <= 0;
        dig <= dig + 1;
      else
        cnt <= cnt + 1;
      end if;
    end if;
  end process;

  with dig select
    nib <= valor(3 downto 0)   when "00",
           valor(7 downto 4)   when "01",
           valor(11 downto 8)  when "10",
           valor(15 downto 12) when others;

  with dig select
    an <= "1110" when "00",       -- DP4, digito menos significativo
          "1101" when "01",
          "1011" when "10",
          "0111" when others;     -- DP1, digito mas significativo

  with nib select
    pat <= "0111111" when "0000",
           "0000110" when "0001",
           "1011011" when "0010",
           "1001111" when "0011",
           "1100110" when "0100",
           "1101101" when "0101",
           "1111101" when "0110",
           "0000111" when "0111",
           "1111111" when "1000",
           "1101111" when "1001",
           "1110111" when "1010",
           "1111100" when "1011",
           "0111001" when "1100",
           "1011110" when "1101",
           "1111001" when "1110",
           "1110001" when others;

  seg(6 downto 0) <= not pat;
  seg(7)          <= '1';         -- punto apagado
end architecture;