-- tb_nucleo.vhd (practica P) : banco de pruebas con verificacion automatica.
--   1. Modo 0: las 8 combinaciones de A, B, Cin contra A + B + Cin.
--   2. Modo 2: 5 pulsos de paso -> ambos contadores en 5.
--   3. Modo 3: secuencia 1,0,1,1 -> alarma.
-- Se ejecuta en ModelSim/Questa, Vivado Simulator o ISim hasta que termine
-- (unos 2 ms simulados). Debe imprimir "PRACTICA P: TODO CORRECTO".
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_nucleo is
end entity;

architecture sim of tb_nucleo is
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal sw  : std_logic_vector(7 downto 0) := (others => '0');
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
    generic map (CLK_HZ => 50_000_000)
    port map (clk => clk, rst => rst, sw => sw, paso => paso, aux => aux,
              uart_rx => '1', uart_tx => tx, led => led, hex => hex, alarma => alarma);

  process
    variable suma : natural;
    variable errores : natural := 0;
  begin
    wait for 100 ns; rst <= '0'; wait for 100 ns;

    -- 1. Modo 0
    for i in 0 to 7 loop
      sw(2 downto 0) <= std_logic_vector(to_unsigned(i, 3));
      wait for 200 ns;
      suma := (i mod 2) + ((i / 2) mod 2) + (i / 4);
      if led(0) /= std_logic(to_unsigned(suma, 2)(0)) or
         led(1) /= std_logic(to_unsigned(suma, 2)(1)) or alarma = '1' then
        report "Modo 0: error con entrada " & integer'image(i) severity error;
        errores := errores + 1;
      end if;
    end loop;

    -- 2. Modo 2 (dos pulsaciones de aux: 0 -> 1 -> 2)
    pulso(aux); pulso(aux);
    sw(7) <= '0';
    for i in 1 to 5 loop pulso(paso); end loop;
    wait for 200 ns;
    if hex(7 downto 0) /= x"55" then
      report "Modo 2: se esperaba 55 y se obtuvo otro valor" severity error;
      errores := errores + 1;
    end if;

    -- 3. Modo 3
    pulso(aux);
    sw(0) <= '1'; pulso(paso);
    sw(0) <= '0'; pulso(paso);
    sw(0) <= '1'; pulso(paso);
    sw(0) <= '1'; pulso(paso);
    wait for 100 ns;
    if alarma /= '1' then
      report "Modo 3: no se detecto 1011" severity error;
      errores := errores + 1;
    end if;

    if errores = 0 then
      report "PRACTICA P: TODO CORRECTO" severity note;
    else
      report "PRACTICA P: " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
