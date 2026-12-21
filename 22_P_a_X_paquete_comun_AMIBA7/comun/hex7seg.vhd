-- hex7seg.vhd : decodificador de un digito hexadecimal a 7 segmentos.
-- Salida "gfedcba" ACTIVA EN BAJO (como en los HEX de la DE10-Lite y de la
-- Cyclone V GX Starter Kit). Si un display es activo en alto, se invierte.
library ieee;
use ieee.std_logic_1164.all;

entity hex7seg is
  port (h   : in  std_logic_vector(3 downto 0);
        seg : out std_logic_vector(6 downto 0));   -- seg(0) = a ... seg(6) = g
end entity;

architecture rtl of hex7seg is
  signal pat : std_logic_vector(6 downto 0);       -- activo en alto
begin
  with h select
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
  seg <= not pat;
end architecture;
