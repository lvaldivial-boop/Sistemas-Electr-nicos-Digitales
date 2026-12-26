-- tb_risc.vhd  (Z.4)
-- Corre el programa de suma hasta HALT y comprueba: M[20] = 74, r3 = 74 y
-- 28 instrucciones ejecutadas en 28 ciclos (CPI = 1).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_risc is
end entity tb_risc;

architecture prueba of tb_risc is
  constant T     : time := 20 ns;
  -- valores esperados: cambiarlos al probar otro programa
  constant E_RES : natural := 74;                  -- M[20] y r3
  constant E_CYC : natural := 28;                  -- instrucciones ejecutadas
  signal clk : std_logic := '0';
  signal rst : std_logic := '1';
  signal r3, res, pc : std_logic_vector(7 downto 0);
  signal cyc : unsigned(15 downto 0);
  signal halt : std_logic;
begin
  clk <= not clk after T/2;

  dut : entity work.risc8
    port map (clk => clk, rst => rst, en => '1', sel_reg => "011",
              reg_out => r3, resul => res, pc_out => pc, ciclos => cyc, halt => halt);

  process
  begin
    wait for 3 * T;
    wait until rising_edge(clk);
    rst <= '0';
    wait until halt = '1' for 10 us;
    wait for T;
    report "M[20] = " & integer'image(to_integer(unsigned(res))) &
           ", r3 = " & integer'image(to_integer(unsigned(r3))) &
           ", ciclos = " & integer'image(to_integer(cyc)) severity note;
    if halt = '1' and to_integer(unsigned(res)) = E_RES and to_integer(unsigned(r3)) = E_RES
       and to_integer(cyc) = E_CYC then
      report "TODO CORRECTO: resultado y ciclos esperados, una instruccion por ciclo" severity note;
    else
      report "FALLO: el resultado o los ciclos no son los esperados" severity failure;
    end if;
    wait;
  end process;
end architecture prueba;
