-- ==========================================================================
--  antirrebote.vhd
--  Sincroniza y filtra un botón; entrega el nivel estable y un pulso de un
--  ciclo cuando se presiona.  Con 50 MHz y BITS=20 el filtro es de ~21 ms.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity antirrebote is
  generic (BITS : integer := 20);
  port (
    clk    : in  std_logic;
    boton  : in  std_logic;     -- activo alto
    nivel  : out std_logic;
    pulso  : out std_logic
  );
end entity;

architecture rtl of antirrebote is
  signal s      : std_logic_vector(1 downto 0) := "00";
  signal estable, previo : std_logic := '0';
  signal cuenta : unsigned(BITS-1 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      s <= s(0) & boton;
      if s(1) = estable then
        cuenta <= (others => '0');
      else
        cuenta <= cuenta + 1;
        if cuenta = to_unsigned(2**BITS - 1, BITS) then
          estable <= s(1);
        end if;
      end if;
      previo <= estable;
    end if;
  end process;
  nivel <= estable;
  pulso <= estable and not previo;
end architecture;
