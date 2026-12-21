-- tb_nucleo.vhd (practica Q) : prueba automatica del sumador/restador.
--   A = 100 (64h), B = 50 (32h): A + B = 96h con V = 1; A - B = 32h con C = 1.
--   A = 5, B = 7: A - B = FEh (-2) con C = 0 y N = 1.
-- Debe imprimir "PRACTICA Q: TODO CORRECTO".
library ieee;
use ieee.std_logic_1164.all;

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
  signal errores : natural := 0;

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
    -- carga A y B y deja el nucleo en el modo 0
    procedure cargar(va, vb : std_logic_vector(7 downto 0)) is
    begin
      rst <= '1'; wait for 100 ns; rst <= '0'; wait for 100 ns;
      sw <= va; pulso(paso);        -- modo 0: A
      pulso(aux);
      sw <= vb; pulso(paso);        -- modo 1: B
      pulso(aux);                   -- modo 2: suma
      sw <= x"00";
      wait for 100 ns;
    end procedure;

    procedure revisar(esperado : std_logic_vector(11 downto 0); txt : string) is
    begin
      if hex(11 downto 0) /= esperado then
        report txt & ": resultado o banderas incorrectos" severity error;
        errores <= errores + 1;
      end if;
    end procedure;
  begin
    cargar(x"64", x"32");
    revisar("0110" & x"96", "100 + 50");      -- C=0 V=1 N=1 Z=0
    pulso(aux); wait for 100 ns;              -- modo 3: resta
    revisar("1000" & x"32", "100 - 50");      -- C=1 V=0 N=0 Z=0

    cargar(x"05", x"07");
    pulso(aux); wait for 100 ns;
    revisar("0010" & x"FE", "5 - 7");         -- C=0 V=0 N=1 Z=0

    wait for 50 ns;
    if errores = 0 then
      report "PRACTICA Q: TODO CORRECTO" severity note;
    else
      report "PRACTICA Q: HAY ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
