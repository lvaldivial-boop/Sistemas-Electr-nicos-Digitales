-- tb_nucleo.vhd (practica T) : arma el analizador con disparo inmediato y
-- muestreo de 20 ns, espera la captura y decodifica por software los primeros
-- caracteres que salen por la UART (115200 baudios): "#T=0", CR, LF, "000 ".
-- Debe imprimir "PRACTICA T: TODO CORRECTO" (unos 1.2 ms simulados).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  constant TBIT : time := 8680 ns;          -- 1 / 115200
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw  : std_logic_vector(7 downto 0) := x"00";
  signal paso, aux : std_logic := '0';
  signal led : std_logic_vector(7 downto 0);
  signal hex : std_logic_vector(15 downto 0);
  signal alarma, tx : std_logic;
  signal fin : boolean := false;
  type str_t is array (0 to 9) of character;
  constant ESPERADO : str_t := ('#', 'T', '=', '0', CR, LF, '0', '0', '0', ' ');
begin
  clk <= not clk after 10 ns when not fin else '0';

  dut : entity work.nucleo
    port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
              uart_rx => '1', uart_tx => tx, led => led, hex => hex, alarma => alarma);

  process
    variable b : std_logic_vector(7 downto 0);
    variable errores : natural := 0;
  begin
    wait for 100 ns; rst <= '0'; wait for 100 ns;
    paso <= '1'; wait for 100 ns; paso <= '0';
    for i in 0 to 9 loop
      wait until tx = '0';                 -- bit de inicio
      wait for TBIT + TBIT / 2;            -- mitad del bit 0
      for j in 0 to 7 loop
        b(j) := tx;
        wait for TBIT;
      end loop;
      if to_integer(unsigned(b)) /= character'pos(ESPERADO(i)) then
        report "Caracter " & integer'image(i) & " incorrecto: " &
               integer'image(to_integer(unsigned(b))) severity error;
        errores := errores + 1;
      end if;
    end loop;
    if alarma /= '1' then
      report "No se registro el disparo" severity error; errores := errores + 1;
    end if;
    if errores = 0 then
      report "PRACTICA T: TODO CORRECTO" severity note;
    else
      report "PRACTICA T: HAY ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
