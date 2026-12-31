-- sine_rom.vhd : un periodo de seno en 64 muestras de 16 bits con signo
-- (amplitud 12000 de 32767, para no saturar la salida de audio).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sine_rom is
  port (
    addr : in  unsigned(5 downto 0);
    q    : out signed(15 downto 0)
  );
end entity;

architecture rtl of sine_rom is
  type rom_t is array (0 to 63) of signed(15 downto 0);
  constant ROM : rom_t := (
    to_signed(0,16), to_signed(1176,16), to_signed(2341,16), to_signed(3483,16), to_signed(4592,16), to_signed(5657,16), to_signed(6667,16), to_signed(7613,16),
    to_signed(8485,16), to_signed(9276,16), to_signed(9978,16), to_signed(10583,16), to_signed(11087,16), to_signed(11483,16), to_signed(11769,16), to_signed(11942,16),
    to_signed(12000,16), to_signed(11942,16), to_signed(11769,16), to_signed(11483,16), to_signed(11087,16), to_signed(10583,16), to_signed(9978,16), to_signed(9276,16),
    to_signed(8485,16), to_signed(7613,16), to_signed(6667,16), to_signed(5657,16), to_signed(4592,16), to_signed(3483,16), to_signed(2341,16), to_signed(1176,16),
    to_signed(0,16), to_signed(-1176,16), to_signed(-2341,16), to_signed(-3483,16), to_signed(-4592,16), to_signed(-5657,16), to_signed(-6667,16), to_signed(-7613,16),
    to_signed(-8485,16), to_signed(-9276,16), to_signed(-9978,16), to_signed(-10583,16), to_signed(-11087,16), to_signed(-11483,16), to_signed(-11769,16), to_signed(-11942,16),
    to_signed(-12000,16), to_signed(-11942,16), to_signed(-11769,16), to_signed(-11483,16), to_signed(-11087,16), to_signed(-10583,16), to_signed(-9978,16), to_signed(-9276,16),
    to_signed(-8485,16), to_signed(-7613,16), to_signed(-6667,16), to_signed(-5657,16), to_signed(-4592,16), to_signed(-3483,16), to_signed(-2341,16), to_signed(-1176,16)
  );
begin
  q <= ROM(to_integer(addr));
end architecture;
