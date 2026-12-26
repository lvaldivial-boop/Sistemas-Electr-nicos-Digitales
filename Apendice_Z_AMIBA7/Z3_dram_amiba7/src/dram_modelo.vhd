-- dram_modelo.vhd  (Z.3)
-- Modelo de una DRAM asincrona de 256 x 8 (16 filas x 16 columnas) con
-- direccion multiplexada: la fila entra con la bajada de RAS_n y la columna
-- con la bajada de CAS_n. Cada fila guarda su "edad": los ciclos desde que se
-- activo por ultima vez. Si llega a T_RET sin activarse, la carga de sus
-- celdas se pierde y la fila queda en 0x00. Activar una fila (leerla,
-- escribirla o refrescarla solo con RAS) la recarga y pone su edad en 0.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dram_modelo is
  generic (T_RET : positive := 2000);            -- ciclos de retencion
  port (
    clk   : in  std_logic;
    addr  : in  std_logic_vector(3 downto 0);    -- fila o columna
    ras_n : in  std_logic;
    cas_n : in  std_logic;
    we_n  : in  std_logic;
    din   : in  std_logic_vector(7 downto 0);
    dout  : out std_logic_vector(7 downto 0)
  );
end entity dram_modelo;

architecture comportamiento of dram_modelo is
  type fila_t  is array (0 to 15) of std_logic_vector(7 downto 0);
  type celdas_t is array (0 to 15) of fila_t;
  signal celdas : celdas_t := (others => (others => (others => '0')));

  type edad_t is array (0 to 15) of natural range 0 to T_RET;
  signal edad : edad_t := (others => 0);

  signal ras_ant, cas_ant : std_logic := '1';
  signal fila   : natural range 0 to 15 := 0;
  signal activa : std_logic := '0';
begin
  process (clk)
    variable r : natural range 0 to 15;
  begin
    if rising_edge(clk) then
      ras_ant <= ras_n;
      cas_ant <= cas_n;

      -- 1) las filas envejecen y, al llegar a T_RET, pierden sus datos
      for k in 0 to 15 loop
        if edad(k) = T_RET - 1 then
          celdas(k) <= (others => (others => '0'));
          edad(k)   <= T_RET;
        elsif edad(k) < T_RET - 1 then
          edad(k) <= edad(k) + 1;
        end if;
      end loop;

      -- 2) bajada de RAS_n: se activa (y se recarga) la fila
      if ras_n = '0' and ras_ant = '1' then
        r := to_integer(unsigned(addr));
        fila    <= r;
        activa  <= '1';
        edad(r) <= 0;
      elsif ras_n = '1' then
        activa <= '0';                           -- precarga
      end if;

      -- 3) bajada de CAS_n con la fila activa: leer o escribir la columna
      if activa = '1' and cas_n = '0' and cas_ant = '1' then
        if we_n = '0' then
          celdas(fila)(to_integer(unsigned(addr))) <= din;
        else
          dout <= celdas(fila)(to_integer(unsigned(addr)));
        end if;
      end if;
    end if;
  end process;
end architecture comportamiento;
