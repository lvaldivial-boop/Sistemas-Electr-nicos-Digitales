-- reloj_s.vhd : divisor de frecuencia del segundero (traduccion de RELOJ_S.tdf, AHDL).
-- Contador binario de 26 bits que cuenta de 0 a LIMIT y regresa a 0 (periodo = LIMIT+1 ciclos).
-- La salida q es el bit PULSE_BIT del contador (en el original, count[25]).
-- Original (Quartus, MAX II): LIMIT = 35_000_000.
-- AMIBA 7 (reloj de 50 MHz): LIMIT = 49_999_999  ->  periodo de exactamente 1 s.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity reloj_s is
  generic (
    LIMIT     : natural := 49_999_999;
    PULSE_BIT : natural := 25
  );
  port (
    clock : in  std_logic;
    rst   : in  std_logic := '0';      -- agregado (no existe en el original): pone el contador en 0
    q     : out std_logic
  );
end entity;

architecture rtl of reloj_s is
  signal count : unsigned(25 downto 0) := (others => '0');
begin
  process (clock)
  begin
    if rising_edge(clock) then
      if rst = '1' then
        count <= (others => '0');
      elsif count < LIMIT then
        count <= count + 1;
      else
        count <= (others => '0');
      end if;
    end if;
  end process;

  q <= count(PULSE_BIT);
end architecture;
