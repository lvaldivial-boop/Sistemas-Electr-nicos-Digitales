-- tb_full_adder.vhd : prueba las 8 combinaciones de la Tabla 0.1.
-- Solo para simular: no se agrega al proyecto de Quartus.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_full_adder is
end entity tb_full_adder;

architecture prueba of tb_full_adder is
  signal a, b, cin, s, cout : std_logic := '0';
begin
  dut : entity work.full_adder
    port map (a => a, b => b, cin => cin, s => s, cout => cout);

  process
    variable v        : std_logic_vector(2 downto 0);
    variable esperado : std_logic_vector(1 downto 0);   -- cout y s
    variable unos     : integer;
    variable errores  : integer := 0;
  begin
    for i in 0 to 7 loop
      v := std_logic_vector(to_unsigned(i, 3));
      a <= v(2);  b <= v(1);  cin <= v(0);
      wait for 10 ns;
      unos := 0;
      for k in v'range loop
        if v(k) = '1' then unos := unos + 1; end if;
      end loop;
      esperado := std_logic_vector(to_unsigned(unos, 2));
      if (cout & s) /= esperado then
        errores := errores + 1;
        report "ERROR en la combinacion a b cin = " & integer'image(i)
          severity error;
      end if;
    end loop;
    if errores = 0 then
      report "TODO CORRECTO: full_adder paso las 8 combinaciones" severity note;
    else
      report "ERROR: fallaron " & integer'image(errores) & " de 8" severity error;
    end if;
    wait;
  end process;
end architecture prueba;
