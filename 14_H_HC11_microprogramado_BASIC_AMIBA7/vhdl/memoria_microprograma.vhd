-- ==========================================================================
--  memoria_microprograma.vhd
--  Memoria de microprograma de 4096 palabras (B.3.2.4).  En el libro es una
--  tabla AHDL; aquí es una ROM síncrona (se infiere en BRAM) cuyo contenido
--  está en microprograma_pkg.vhd, generado por herramientas/microcodigo.py.
--  Se direcciona con el estado siguiente, de modo que 'uw' es la micropalabra
--  del estado presente.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.microprograma_pkg.all;

entity memoria_microprograma is
  port (
    clk : in  std_logic;
    en  : in  std_logic;
    dir : in  std_logic_vector(11 downto 0);
    uw  : out t_uw
  );
end entity;

architecture rtl of memoria_microprograma is
  signal dato : t_uw := MICROPROGRAMA(0);
  -- XST: "block" usa BRAM; "distributed" la implanta con LUTs
  attribute rom_style : string;
  attribute rom_style of dato : signal is "block";
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if en = '1' then
        dato <= MICROPROGRAMA(to_integer(unsigned(dir)));
      end if;
    end if;
  end process;
  uw <= dato;
end architecture;
