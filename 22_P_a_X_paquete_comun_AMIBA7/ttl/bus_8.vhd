-- bus_8.vhd : bus de datos de 8 bits armado con multiplexor.
-- Cada fuente entrega su valor (val) y si lo esta colocando en el bus (oe).
-- Equivale a varios chips de tres estados conectados al mismo bus:
--   * una sola fuente habilitada: el bus toma su valor;
--   * ninguna: el bus "flota". En TTL LS una entrada al aire se lee como 1,
--     asi que el modelo entrega x"FF" y activa 'flotando';
--   * dos o mas: en la protoboard seria un corto entre salidas. El modelo
--     entrega el AND de los valores (la salida en 0 gana, como en TTL) y
--     activa 'conflicto' para encender un LED de alarma.
library ieee;
use ieee.std_logic_1164.all;

package bus_pkg is
  type slv8_array is array (natural range <>) of std_logic_vector(7 downto 0);
end package;

library ieee;
use ieee.std_logic_1164.all;
use work.bus_pkg.all;

entity bus_8 is
  generic (N : positive := 4);
  port (val       : in  slv8_array(0 to N-1);
        oe        : in  std_logic_vector(N-1 downto 0);
        bus_out   : out std_logic_vector(7 downto 0);
        flotando  : out std_logic;
        conflicto : out std_logic);
end entity;

architecture rtl of bus_8 is
begin
  process(val, oe)
    variable acc : std_logic_vector(7 downto 0);
    variable cnt : natural range 0 to N;
  begin
    acc := (others => '1');
    cnt := 0;
    for i in 0 to N-1 loop
      if oe(i) = '1' then
        acc := acc and val(i);
        cnt := cnt + 1;
      end if;
    end loop;
    bus_out <= acc;
    if cnt = 0 then flotando <= '1'; else flotando <= '0'; end if;
    if cnt > 1 then conflicto <= '1'; else conflicto <= '0'; end if;
  end process;
end architecture;
