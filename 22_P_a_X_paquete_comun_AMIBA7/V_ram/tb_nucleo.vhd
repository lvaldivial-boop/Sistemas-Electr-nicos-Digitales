-- tb_nucleo.vhd (practica V) : programa 11h, 22h y 33h en las direcciones
-- 0, 1 y 2 y luego corre el modulo: cada dos pulsos de reloj (T0, T1) el
-- registro OUT debe mostrar el siguiente byte. Se prueba con 74LS189 y con
-- 74LS289. Debe imprimir "PRACTICA V: TODO CORRECTO" dos veces.
library ieee;
use ieee.std_logic_1164.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  signal clk : std_logic := '0';
  signal fin : boolean := false;
begin
  clk <= not clk after 10 ns when not fin else '0';
  fin <= true after 20 us;                   -- las dos pruebas terminan antes

  g : for k in 0 to 1 generate
    signal rst : std_logic := '1';
    signal sw  : std_logic_vector(7 downto 0) := x"00";
    signal paso, aux : std_logic := '0';
    signal led : std_logic_vector(7 downto 0);
    signal hex : std_logic_vector(15 downto 0);
    signal alarma, tx : std_logic;
  begin
    dut : entity work.nucleo
      generic map (USAR_289 => (k = 1))
      port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
                uart_rx => '1', uart_tx => tx, led => led, hex => hex, alarma => alarma);

    process
      type bytes_t is array (0 to 2) of std_logic_vector(7 downto 0);
      constant PROG : bytes_t := (x"11", x"22", x"33");
      variable errores : natural := 0;
      procedure pulso(signal s : out std_logic) is
      begin
        s <= '1'; wait for 200 ns; s <= '0'; wait for 200 ns;
      end procedure;
    begin
      wait for 100 ns; rst <= '0'; wait for 100 ns;
      sw <= x"00"; pulso(paso);              -- modo 0: direccion 0
      pulso(aux);                            -- modo 1
      for i in 0 to 2 loop
        sw <= PROG(i); pulso(paso);          -- escribe y avanza
      end loop;
      pulso(aux);                            -- modo 2: corrida
      for i in 0 to 2 loop
        pulso(paso); pulso(paso);            -- T0 y T1
        if led /= PROG(i) or alarma = '1' then
          report "Byte " & integer'image(i) & " incorrecto" severity error;
          errores := errores + 1;
        end if;
      end loop;
      if errores = 0 then
        report "PRACTICA V: TODO CORRECTO (USAR_289 = " & boolean'image(k = 1) & ")"
          severity note;
      else
        report "PRACTICA V: HAY ERRORES" severity error;
      end if;
      wait;
    end process;
  end generate;
end architecture;
