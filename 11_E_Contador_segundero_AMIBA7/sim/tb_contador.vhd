-- tb_contador.vhd : banco de pruebas del segundero (apendice E), para ModelSim o Vivado.
-- El divisor se acelera: LIMIT = 99 y PULSE_BIT = 6 (un "segundo" = 100 ciclos = 2 us).
-- Se simulan dos copias de "nuevo": la sincrona (RIPPLE = false) y la de rizo (RIPPLE = true).
-- Revisa: 130 pulsos, el conteo 0..127 con vuelta a 0, que las dos versiones coincidan y el reset.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_contador is
end entity;

architecture sim of tb_contador is
  constant T : time := 20 ns;
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal pulso_s, pulso_r : std_logic;
  signal conteo_s, conteo_r : std_logic_vector(6 downto 0);
  signal pulsos : integer := 0;              -- flancos de bajada contados por el banco
  signal fin : boolean := false;
begin
  clk <= not clk after T / 2 when not fin else '0';

  sinc : entity work.nuevo
    generic map (LIMIT => 99, PULSE_BIT => 6, RIPPLE => false)
    port map (clk => clk, rst => rst, pulso => pulso_s, conteo => conteo_s);
  rizo : entity work.nuevo
    generic map (LIMIT => 99, PULSE_BIT => 6, RIPPLE => true)
    port map (clk => clk, rst => rst, pulso => pulso_r, conteo => conteo_r);

  process
    variable errores : integer := 0;
    variable vuelta : boolean := false;
    procedure revisar(c : boolean; m : string) is
    begin
      if not c then report "ERROR: " & m severity error; errores := errores + 1; end if;
    end procedure;
  begin
    rst <= '1'; wait for 200 ns;
    wait until rising_edge(clk); rst <= '0';
    for n in 1 to 130 loop
      wait until falling_edge(pulso_s);
      wait for 5 * T;                         -- deja que ambos contadores actualicen
      pulsos <= n;
      revisar(to_integer(unsigned(conteo_s)) = n mod 128,
              "conteo sincrono = " & integer'image(to_integer(unsigned(conteo_s))) & " tras " & integer'image(n) & " pulsos");
      revisar(conteo_s = conteo_r, "la version de rizo no coincide en el pulso " & integer'image(n));
      if n = 128 and to_integer(unsigned(conteo_s)) = 0 then vuelta := true; end if;
    end loop;
    revisar(vuelta, "no hubo vuelta de 127 a 0");
    report "Despues de 130 pulsos: conteo = " & integer'image(to_integer(unsigned(conteo_s)));
    rst <= '1'; wait for 4 * T;
    revisar(unsigned(conteo_s) = 0 and unsigned(conteo_r) = 0, "el reset no puso el conteo en 0");
    if errores = 0 then
      report "tb_contador OK: 130 pulsos, 0..127 con vuelta a 0, sincrono = rizo, reset" severity note;
    else
      report "tb_contador: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
