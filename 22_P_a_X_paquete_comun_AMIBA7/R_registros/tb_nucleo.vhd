-- tb_nucleo.vhd (practica R) : ejecuta el microprograma paso a paso.
--   SW = 5: T0 A=5, T1 B=5; SW = 3: T2 A=3, T3 A=3+5=8, T4 OUT=8,
--   T5 B=8-5=3, T6 OUT=3, T7 conflicto (alarma).
-- Debe imprimir "PRACTICA R: TODO CORRECTO".
library ieee;
use ieee.std_logic_1164.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw  : std_logic_vector(7 downto 0) := x"05";
  signal paso, aux : std_logic := '0';
  signal led : std_logic_vector(7 downto 0);
  signal hex : std_logic_vector(15 downto 0);
  signal alarma, tx : std_logic;
  signal fin : boolean := false;

  procedure pulso(signal s : out std_logic) is
  begin
    s <= '1'; wait for 200 ns; s <= '0'; wait for 200 ns;
  end procedure;
begin
  clk <= not clk after 10 ns when not fin else '0';

  dut : entity work.nucleo
    port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
              uart_rx => '1', uart_tx => tx, led => led, hex => hex, alarma => alarma);

  process
    variable errores : natural := 0;
  begin
    wait for 100 ns; rst <= '0'; wait for 100 ns;
    pulso(paso);                 -- T0
    pulso(paso);                 -- T1
    sw <= x"03";
    pulso(paso);                 -- T2
    pulso(paso);                 -- T3
    pulso(paso);                 -- T4
    if led /= x"08" then
      report "T4: OUT deberia valer 08" severity error; errores := errores + 1;
    end if;
    pulso(paso);                 -- T5
    pulso(paso);                 -- T6
    if led /= x"03" then
      report "T6: OUT deberia valer 03" severity error; errores := errores + 1;
    end if;
    -- ahora estamos en T7
    if hex(15 downto 12) /= x"7" or alarma /= '1' then
      report "T7: se esperaba conflicto en el bus" severity error; errores := errores + 1;
    end if;
    if errores = 0 then
      report "PRACTICA R: TODO CORRECTO" severity note;
    else
      report "PRACTICA R: HAY ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
