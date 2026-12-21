-- ==========================================================================
--  logica_seleccion.vhd
--  Lógica de selección (B.3.2.3).  Genera cc para el secuenciador:
--      cc = 0  si  variable_probada = VF   (se toma el salto)
--      cc = 1  en otro caso                (continúa con uPC)
--
--  Prueba: 0 Qx(='0', salto incondicional)  1 C   2 V   3 Z   4 N
--          5 C+Z   6 V xor N   7 Z+(V xor N)  8 D7   9 INT   A Qo   B FC
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity logica_seleccion is
  port (
    prueba : in  std_logic_vector(3 downto 0);
    vf     : in  std_logic;
    ccr    : in  std_logic_vector(7 downto 0);   -- S X H I N Z V C
    int_i  : in  std_logic;
    d7     : in  std_logic;
    qo     : in  std_logic;
    fc     : in  std_logic;
    cc     : out std_logic
  );
end entity;

architecture rtl of logica_seleccion is
  signal var : std_logic;
  signal c, v, z, n : std_logic;
begin
  c <= ccr(0);  v <= ccr(1);  z <= ccr(2);  n <= ccr(3);

  process (prueba, c, v, z, n, int_i, d7, qo, fc)
  begin
    case to_integer(unsigned(prueba)) is
      when 1      => var <= c;
      when 2      => var <= v;
      when 3      => var <= z;
      when 4      => var <= n;
      when 5      => var <= c or z;
      when 6      => var <= v xor n;
      when 7      => var <= z or (v xor n);
      when 8      => var <= d7;
      when 9      => var <= int_i;
      when 10     => var <= qo;
      when 11     => var <= fc;
      when others => var <= '0';                 -- Qx
    end case;
  end process;

  cc <= '0' when var = vf else '1';
end architecture;
