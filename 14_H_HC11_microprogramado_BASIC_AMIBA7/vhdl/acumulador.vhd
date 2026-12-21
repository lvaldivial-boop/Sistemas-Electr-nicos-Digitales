-- ==========================================================================
--  acumulador.vhd
--  Registro acumulador de 8 bits (ACCA / ACCB).  Sección 5.4.1 y B.2.1.
--
--  ctrl : 00 mantiene
--         01 carga la parte baja del bus de datos interno
--         10 carga la parte alta del bus de datos interno
--  Como en el Apéndice B, el bus bidireccional se separa en entrada y salida.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;

entity acumulador is
  port (
    clk    : in  std_logic;
    ce     : in  std_logic;                       -- habilitación de reloj
    ctrl   : in  std_logic_vector(1 downto 0);
    bus_in : in  std_logic_vector(15 downto 0);   -- bus de datos interno
    q      : out std_logic_vector(7 downto 0);
    n      : out std_logic;                       -- bandera de negativo
    z      : out std_logic                        -- bandera de cero
  );
end entity;

architecture rtl of acumulador is
  signal r : std_logic_vector(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if ce = '1' then
        case ctrl is
          when "01"   => r <= bus_in(7 downto 0);
          when "10"   => r <= bus_in(15 downto 8);
          when others => null;
        end case;
      end if;
    end if;
  end process;

  q <= r;
  n <= r(7);
  z <= '1' when r = x"00" else '0';
end architecture;
