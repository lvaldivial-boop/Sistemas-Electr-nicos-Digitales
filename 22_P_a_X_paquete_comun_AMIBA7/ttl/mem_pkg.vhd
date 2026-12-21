-- mem_pkg.vhd : tipo arreglo de bytes para las memorias emuladas.
library ieee;
use ieee.std_logic_1164.all;

package mem_pkg is
  type byte_array is array (natural range <>) of std_logic_vector(7 downto 0);
end package;

