-- ==========================================================================
--  registro_direcciones.vhd
--  Registro de direcciones: conecta el bus de direcciones interno con el
--  bus de direcciones externo (Figura 6.1, señal CBD).
--  'sig' es el valor que tendrá después del próximo flanco; la memoria
--  externa síncrona (BRAM) lo usa para leer sin perder un ciclo.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;

entity registro_direcciones is
  port (
    clk     : in  std_logic;
    ce      : in  std_logic;
    cbd     : in  std_logic;
    bus_dir : in  std_logic_vector(15 downto 0);
    q       : out std_logic_vector(15 downto 0);
    sig     : out std_logic_vector(15 downto 0)
  );
end entity;

architecture rtl of registro_direcciones is
  signal r : std_logic_vector(15 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if ce = '1' and cbd = '1' then
        r <= bus_dir;
      end if;
    end if;
  end process;

  q   <= r;
  sig <= bus_dir when cbd = '1' else r;
end architecture;
