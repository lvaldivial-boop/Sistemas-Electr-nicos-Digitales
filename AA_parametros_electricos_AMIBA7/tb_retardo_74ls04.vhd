-- tb_retardo_74ls04.vhd : retardo de cinco inversores 74LS04 en cadena.
-- Los retardos son los de la hoja de datos (Texas Instruments), con 15 pF:
--   tPLH = 9 ns tipico, 15 ns maximo (la salida sube)
--   tPHL = 10 ns tipico, 15 ns maximo (la salida baja)
-- El resultado es CALCULADO; no sustituye la medicion con osciloscopio.
library ieee;
use ieee.std_logic_1164.all;

entity inv_ls04 is
  generic (tplh : time := 9 ns; tphl : time := 10 ns);
  port (a : in std_logic; y : out std_logic);
end entity;

architecture modelo of inv_ls04 is
begin
  y <= '1' after tplh when a = '0' else
       '0' after tphl when a = '1' else 'X';
end architecture;

library ieee;
use ieee.std_logic_1164.all;

entity tb_retardo is
end entity;

architecture sim of tb_retardo is
  signal entrada : std_logic := '0';                 -- onda de 1 MHz (GPIO2)
  signal tip, max : std_logic_vector(0 to 5);        -- (0) entrada, (5) salida
begin
  tip(0) <= entrada;
  max(0) <= entrada;

  cadena : for i in 0 to 4 generate
    u_tip : entity work.inv_ls04 port map (a => tip(i), y => tip(i+1));
    u_max : entity work.inv_ls04 generic map (tplh => 15 ns, tphl => 15 ns)
                                 port map (a => max(i), y => max(i+1));
  end generate;

  process
    variable t0 : time;
    procedure mide (nivel : in std_logic; nombre : in string) is
      variable tt, tm : time;
    begin
      entrada <= nivel;
      t0 := now;
      wait until tip(5)'event;  tt := now - t0;
      wait until max(5)'event;  tm := now - t0;
      report nombre & ": tipico " & time'image(tt) & " (" & time'image(tt/5) &
             " por compuerta), maximo " & time'image(tm) & " (" &
             time'image(tm/5) & " por compuerta)";
      if nivel = '1' then
        assert tt = 48 ns and tm = 75 ns report "ERROR en el retardo" severity failure;
      else
        assert tt = 47 ns and tm = 75 ns report "ERROR en el retardo" severity failure;
      end if;
      wait for 500 ns - (now - t0);
    end procedure;
  begin
    wait for 500 ns;
    mide('1', "La entrada sube");
    mide('0', "La entrada baja");
    mide('1', "La entrada sube");
    mide('0', "La entrada baja");
    report "TODO CORRECTO";
    wait;
  end process;
end architecture;
