-- tb_nucleo.vhd (practica S) : prueba del modulo de reloj con 555 emulados.
-- Para que la simulacion sea corta se usa CLK_HZ = 1 MHz en el generic (el
-- reloj del banco de pruebas sigue siendo de 50 MHz, solo cambia la escala):
--   sw = 0 -> R1 = 1 k, R2 = 1 k, C = 1 uF -> periodo teorico 2.08 ms
--   La medicion debe dar 0002 (ms enteros) y el contador debe avanzar.
--   Luego aux (MANUAL) y dos pulsaciones de paso -> hex = 0002 pulsos.
-- Debe imprimir "PRACTICA S: TODO CORRECTO".
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw  : std_logic_vector(7 downto 0) := x"00";
  signal paso, aux : std_logic := '0';
  signal led : std_logic_vector(7 downto 0);
  signal hex : std_logic_vector(15 downto 0);
  signal alarma, tx : std_logic;
  signal fin : boolean := false;
begin
  clk <= not clk after 10 ns when not fin else '0';

  dut : entity work.nucleo
    generic map (CLK_HZ => 1_000_000)
    port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
              uart_rx => '1', uart_tx => tx, led => led, hex => hex, alarma => alarma);

  process
    variable errores : natural := 0;
    variable c0 : unsigned(7 downto 0);
  begin
    wait for 1 us; rst <= '0';
    wait for 200 us;                       -- unos 4 periodos (41 us cada uno)
    if hex /= x"0002" then
      report "AUTO: el periodo medido deberia ser 0002 ms" severity error;
      errores := errores + 1;
    end if;
    c0 := unsigned(led);
    wait for 100 us;
    if unsigned(led) = c0 then
      report "AUTO: el contador no avanza" severity error; errores := errores + 1;
    end if;

    -- MANUAL
    aux <= '1'; wait for 1 us; aux <= '0'; wait for 1 us;
    for i in 1 to 2 loop
      paso <= '1'; wait for 1 us; paso <= '0';
      wait for 3 ms;                       -- el pulso dura 1.1 R C = 2.2 ms aqui
    end loop;
    if hex /= x"0002" then
      report "MANUAL: se esperaban 2 pulsos" severity error; errores := errores + 1;
    end if;

    if errores = 0 then
      report "PRACTICA S: TODO CORRECTO" severity note;
    else
      report "PRACTICA S: HAY ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
