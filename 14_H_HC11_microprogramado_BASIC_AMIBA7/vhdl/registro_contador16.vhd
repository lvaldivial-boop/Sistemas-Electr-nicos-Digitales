-- ==========================================================================
--  registro_contador16.vhd
--  Registro contador de 16 bits (Sección 5.4.3 y B.2.2).  Se usa para el
--  contador de programa (PC), el apuntador de pila (SP), los índices X e Y y
--  el registro auxiliar (RA).
--
--  ctrl : 000 mantiene          100 carga parte alta (bus(15..8))
--         001 incrementa        101 carga 16 bits
--         010 decrementa        110 borra
--         011 carga parte baja  111 suma el bus de direcciones (sólo si
--                                   CON_SUMA = true; se usa en RA para
--                                   calcular direcciones indexadas y saltos)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity registro_contador16 is
  generic (
    CON_SUMA : boolean := false
  );
  port (
    clk     : in  std_logic;
    ce      : in  std_logic;
    ctrl    : in  std_logic_vector(2 downto 0);
    bus_in  : in  std_logic_vector(15 downto 0);   -- bus de datos interno
    bus_dir : in  std_logic_vector(15 downto 0);   -- bus de direcciones interno
    q       : out std_logic_vector(15 downto 0);
    n       : out std_logic;
    z       : out std_logic
  );
end entity;

architecture rtl of registro_contador16 is
  signal r : unsigned(15 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if ce = '1' then
        case ctrl is
          when "001"  => r <= r + 1;
          when "010"  => r <= r - 1;
          when "011"  => r(7 downto 0)  <= unsigned(bus_in(7 downto 0));
          when "100"  => r(15 downto 8) <= unsigned(bus_in(15 downto 8));
          when "101"  => r <= unsigned(bus_in);
          when "110"  => r <= (others => '0');
          when "111"  =>
            if CON_SUMA then
              r <= r + unsigned(bus_dir);
            end if;
          when others => null;
        end case;
      end if;
    end if;
  end process;

  q <= std_logic_vector(r);
  n <= r(15);
  z <= '1' when r = 0 else '0';
end architecture;
