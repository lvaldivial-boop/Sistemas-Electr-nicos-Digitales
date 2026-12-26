-- valor7seg.vhd  (Apendice Z, AMIBA 7)
-- Convierte un valor de 16 bits en los cuatro codigos de display7seg.vhd:
--   hex = '1': cuatro digitos hexadecimales (0000 a FFFF)
--   hex = '0': decimal de 0 a 9999; si el valor pasa de 9999 muestra "----"
--             y hay que cambiar a hexadecimal.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity valor7seg is
  port (
    valor : in  unsigned(15 downto 0);
    hex   : in  std_logic;
    d1, d2, d3, d4 : out std_logic_vector(4 downto 0)    -- d1 = izquierda
  );
end entity valor7seg;

architecture rtl of valor7seg is
  -- binario a BCD por "sumar 3 y desplazar" (double dabble): 16 bits -> 5 digitos
  function a_bcd(b : unsigned(15 downto 0)) return unsigned is
    variable r : unsigned(35 downto 0) := (others => '0');   -- 20 BCD + 16 binario
  begin
    r(15 downto 0) := b;
    for k in 0 to 15 loop
      for d in 0 to 4 loop
        if r(16 + 4*d + 3 downto 16 + 4*d) > 4 then
          r(16 + 4*d + 3 downto 16 + 4*d) := r(16 + 4*d + 3 downto 16 + 4*d) + 3;
        end if;
      end loop;
      r := r(34 downto 0) & '0';
    end loop;
    return r(35 downto 16);
  end function;

  function cod(n : unsigned(3 downto 0)) return std_logic_vector is
  begin
    return std_logic_vector(resize(n, 5));
  end function;

  constant GUION : std_logic_vector(4 downto 0) := "10011";  -- codigo 19 = "-"
  signal bcd : unsigned(19 downto 0);
begin
  bcd <= a_bcd(valor);

  process (valor, hex, bcd)
  begin
    if hex = '1' then
      d1 <= cod(valor(15 downto 12)); d2 <= cod(valor(11 downto 8));
      d3 <= cod(valor(7 downto 4));   d4 <= cod(valor(3 downto 0));
    elsif bcd(19 downto 16) /= 0 then                -- mas de 9999
      d1 <= GUION; d2 <= GUION; d3 <= GUION; d4 <= GUION;
    else
      d1 <= cod(bcd(15 downto 12)); d2 <= cod(bcd(11 downto 8));
      d3 <= cod(bcd(7 downto 4));   d4 <= cod(bcd(3 downto 0));
    end if;
  end process;
end architecture rtl;
