-- ==========================================================================
--  memoria_externa.vhd
--  Memoria de programa y datos (B.4.2), 2**MEM_BITS_DIR bytes, inicializada
--  con el programa de programa_pkg.vhd (generado por el ensamblador).
--
--  Se infiere como BRAM de doble puerto:
--    * escritura en la dirección actual del registro de direcciones
--    * lectura con la dirección siguiente (dir_sig), así 'dout' corresponde
--      a la dirección presente sin ciclos de espera (lectura "asíncrona"
--      equivalente a la del libro).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.programa_pkg.all;

entity memoria_externa is
  port (
    clk     : in  std_logic;
    we      : in  std_logic;                                   -- escritura
    dir_esc : in  std_logic_vector(MEM_BITS_DIR-1 downto 0);
    din     : in  std_logic_vector(7 downto 0);
    en_lec  : in  std_logic;
    dir_lec : in  std_logic_vector(MEM_BITS_DIR-1 downto 0);
    dout    : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of memoria_externa is
  signal ram  : t_mem := PROGRAMA;
  signal dato : std_logic_vector(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        ram(to_integer(unsigned(dir_esc))) <= din;
      end if;
      if en_lec = '1' then
        dato <= ram(to_integer(unsigned(dir_lec)));
      end if;
    end if;
  end process;
  dout <= dato;
end architecture;
