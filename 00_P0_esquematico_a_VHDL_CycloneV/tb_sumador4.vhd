-- tb_sumador4.vhd : prueba exhaustiva de 512 combinaciones (A, B y cin).
-- Compara a la vez el sumador estructural y el de comportamiento contra
-- la suma de enteros. Solo para simular.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sumador4 is
end entity tb_sumador4;

architecture prueba of tb_sumador4 is
  signal a, b     : std_logic_vector(3 downto 0) := "0000";
  signal cin      : std_logic := '0';
  signal sw       : std_logic_vector(7 downto 0);
  signal key      : std_logic_vector(1 downto 0);
  signal ledr     : std_logic_vector(7 downto 0);
  signal s_rtl    : std_logic_vector(3 downto 0);
  signal cout_rtl : std_logic;
  signal r_est    : std_logic_vector(4 downto 0);   -- resultado estructural
  signal r_rtl    : std_logic_vector(4 downto 0);   -- resultado de comportamiento
begin
  sw    <= b & a;
  key   <= (not cin) & '1';        -- KEY[1] oprimido (0) significa cin = 1
  r_est <= ledr(4 downto 0);
  r_rtl <= cout_rtl & s_rtl;

  estructural : entity work.sumador4_top
    port map (SW => sw, KEY => key, LEDR => ledr);
  rtl : entity work.sumador4_rtl
    port map (a => a, b => b, cin => cin, s => s_rtl, cout => cout_rtl);

  process
    variable esperado : std_logic_vector(4 downto 0);
    variable errores  : integer := 0;
  begin
    for c in 0 to 1 loop
      for i in 0 to 15 loop
        for j in 0 to 15 loop
          a <= std_logic_vector(to_unsigned(i, 4));
          b <= std_logic_vector(to_unsigned(j, 4));
          if c = 1 then cin <= '1'; else cin <= '0'; end if;
          wait for 10 ns;
          esperado := std_logic_vector(to_unsigned(i + j + c, 5));
          if r_est /= esperado then
            errores := errores + 1;
            report "ERROR estructural: " & integer'image(i) & " + " &
                   integer'image(j) & " + " & integer'image(c) severity error;
          end if;
          if r_rtl /= esperado then
            errores := errores + 1;
            report "ERROR comportamiento: " & integer'image(i) & " + " &
                   integer'image(j) & " + " & integer'image(c) severity error;
          end if;
        end loop;
      end loop;
    end loop;
    if errores = 0 then
      report "TODO CORRECTO: 512 combinaciones" severity note;
    else
      report "ERROR: " & integer'image(errores) & " diferencias" severity error;
    end if;
    wait;
  end process;
end architecture prueba;
