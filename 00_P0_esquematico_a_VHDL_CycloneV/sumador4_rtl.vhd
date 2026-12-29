-- sumador4_rtl.vhd : sumador de 4 bits descrito por comportamiento.
-- Dice QUE hace el circuito; Quartus elige las compuertas.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sumador4_rtl is
  port (
    a, b : in  std_logic_vector(3 downto 0);
    cin  : in  std_logic;
    s    : out std_logic_vector(3 downto 0);
    cout : out std_logic
  );
end entity sumador4_rtl;

architecture comportamiento of sumador4_rtl is
begin
  process (a, b, cin)
    variable suma : unsigned(4 downto 0);   -- 5 bits: acarreo y suma
  begin
    suma := resize(unsigned(a), 5) + resize(unsigned(b), 5);
    if cin = '1' then
      suma := suma + 1;
    end if;
    s    <= std_logic_vector(suma(3 downto 0));
    cout <= suma(4);
  end process;
end architecture comportamiento;
