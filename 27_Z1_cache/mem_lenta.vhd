-- mem_lenta.vhd  (Z.1)
-- Memoria principal lenta: 256 lineas de 32 bits (1 KB). Entrega una linea
-- completa LAT ciclos despues de la peticion. El contenido inicial es
-- byte(a) = (7*a + 3) mod 256, para que el banco de pruebas pueda comprobar
-- cada dato leido.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mem_lenta is
  generic (LAT : positive := 8);                     -- ciclos de latencia
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    mem_req  : in  std_logic;                        -- pulso de peticion
    mem_line : in  std_logic_vector(7 downto 0);     -- numero de linea
    mem_ack  : out std_logic;                        -- pulso: dato listo
    mem_data : out std_logic_vector(31 downto 0)     -- linea (byte 0 abajo)
  );
end entity mem_lenta;

architecture rtl of mem_lenta is
  type ram_t is array (0 to 255) of std_logic_vector(31 downto 0);

  function byte_de(a : natural) return std_logic_vector is
  begin
    return std_logic_vector(to_unsigned((7 * a + 3) mod 256, 8));
  end function;

  function init_ram return ram_t is
    variable r : ram_t;
  begin
    for l in 0 to 255 loop
      r(l) := byte_de(4*l + 3) & byte_de(4*l + 2) & byte_de(4*l + 1) & byte_de(4*l);
    end loop;
    return r;
  end function;

  signal ram    : ram_t := init_ram;
  signal ocupada: std_logic := '0';
  signal cnt    : natural range 0 to LAT := 0;
  signal linea  : unsigned(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      mem_ack <= '0';
      if rst = '1' then
        ocupada <= '0';
        cnt     <= 0;
      elsif ocupada = '0' then
        if mem_req = '1' then
          ocupada <= '1';
          cnt     <= LAT - 1;
          linea   <= unsigned(mem_line);
        end if;
      else
        if cnt = 0 then
          mem_data <= ram(to_integer(linea));
          mem_ack  <= '1';
          ocupada  <= '0';
        else
          cnt <= cnt - 1;
        end if;
      end if;
    end if;
  end process;
end architecture rtl;
