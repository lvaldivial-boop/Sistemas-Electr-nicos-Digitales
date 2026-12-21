-- tb_nucleo.vhd (practica U) : envia por la UART "W 012 A5" y "R 012" y
-- comprueba que el dato leido (led) sea A5 y la direccion (hex) 012. Luego
-- pasa al modo manual, escribe 3Ch con paso en la direccion 000 y la relee.
-- Debe imprimir "PRACTICA U: TODO CORRECTO" (unos 6 ms simulados).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  constant TBIT : time := 8680 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw  : std_logic_vector(7 downto 0) := x"00";
  signal paso, aux : std_logic := '0';
  signal rx  : std_logic := '1';
  signal led : std_logic_vector(7 downto 0);
  signal hex : std_logic_vector(15 downto 0);
  signal alarma, tx : std_logic;
  signal fin : boolean := false;

  procedure enviar(signal l : out std_logic; s : string) is
    variable b : std_logic_vector(7 downto 0);
  begin
    for i in s'range loop
      b := std_logic_vector(to_unsigned(character'pos(s(i)), 8));
      l <= '0'; wait for TBIT;
      for j in 0 to 7 loop l <= b(j); wait for TBIT; end loop;
      l <= '1'; wait for 2 * TBIT;
    end loop;
  end procedure;
begin
  clk <= not clk after 10 ns when not fin else '0';

  dut : entity work.nucleo
    port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
              uart_rx => rx, uart_tx => tx, led => led, hex => hex, alarma => alarma);

  process
    variable errores : natural := 0;
  begin
    wait for 100 ns; rst <= '0'; wait for 1 us;
    enviar(rx, "W 012 A5" & CR);
    wait for 2 ms;                           -- tWC = 1 ms
    enviar(rx, "R 012" & CR);
    wait for 200 us;
    if led /= x"A5" or hex(11 downto 0) /= x"012" then
      report "UART: lectura incorrecta" severity error; errores := errores + 1;
    end if;

    -- modo manual
    aux <= '1'; wait for 100 ns; aux <= '0'; wait for 1 us;
    sw <= x"3C";
    paso <= '1'; wait for 100 ns; paso <= '0';
    wait for 1500 us;                        -- escritura + relectura de la 001
    aux <= '1'; wait for 100 ns; aux <= '0'; -- modo 2
    wait for 100 ns;
    aux <= '1'; wait for 100 ns; aux <= '0'; -- de vuelta al modo 0
    wait for 1 us;
    enviar(rx, "R 000" & CR);
    wait for 200 us;
    if led /= x"3C" then
      report "Manual: la direccion 000 deberia valer 3C" severity error;
      errores := errores + 1;
    end if;

    if errores = 0 then
      report "PRACTICA U: TODO CORRECTO" severity note;
    else
      report "PRACTICA U: HAY ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
