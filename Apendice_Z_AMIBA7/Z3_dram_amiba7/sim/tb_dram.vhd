-- tb_dram.vhd  (Z.3)
-- Dos corridas con T_RET = 2000, T_REF = 100 y ESPERA = 5000 ciclos:
--   con refresco:  0 bytes erroneos
--   sin refresco:  256 bytes erroneos (todas las filas se descargan)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_dram is
end entity tb_dram;

architecture prueba of tb_dram is
  constant T : time := 20 ns;
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal ref_en : std_logic := '1';
  signal err    : unsigned(8 downto 0);
  signal nref   : unsigned(15 downto 0);
  signal listo  : std_logic;
begin
  clk <= not clk after T/2;

  dut : entity work.prueba_dram
    generic map (T_RET => 2000, T_REF => 100, ESPERA => 5000)
    port map (clk => clk, rst => rst, ref_en => ref_en,
              errores => err, refrescos => nref, listo => listo);

  process
    variable errores : natural := 0;
    type esperado_t is array (0 to 1) of natural;
    constant E_ERR : esperado_t := (0, 256);
  begin
    for k in 0 to 1 loop
      rst <= '1';
      if k = 0 then ref_en <= '1'; else ref_en <= '0'; end if;
      wait for 5 * T;
      wait until rising_edge(clk);
      rst <= '0';
      wait until listo = '1';
      wait for 2 * T;
      report "Refresco " & std_logic'image(ref_en) & ": bytes erroneos " &
             integer'image(to_integer(err)) & ", filas refrescadas " &
             integer'image(to_integer(nref)) severity note;
      if to_integer(err) /= E_ERR(k) then
        errores := errores + 1;
        report "ERROR: se esperaban " & integer'image(E_ERR(k)) & " bytes erroneos" severity error;
      end if;
    end loop;
    if errores = 0 then
      report "TODO CORRECTO: con refresco no se pierde nada y sin refresco se pierde toda la memoria" severity note;
    else
      report "FALLO: revisar los mensajes ERROR" severity failure;
    end if;
    wait;
  end process;
end architecture prueba;
