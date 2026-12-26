-- tb_vm.vhd  (Z.2)
-- Corre los cuatro patrones con LAT = 40 y compara aciertos y fallos de TLB,
-- fallos de pagina y ciclos con el previo. Revisa cada byte: (5*v + 1) mod 256.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vm is
end entity tb_vm;

architecture prueba of tb_vm is
  constant T : time := 20 ns;
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal patron : std_logic_vector(1 downto 0) := "00";
  signal th, tm, pf, cyc : unsigned(15 downto 0);
  signal listo, ack : std_logic;
  signal va : std_logic_vector(11 downto 0);
  signal d  : std_logic_vector(7 downto 0);
  signal err_datos : natural := 0;

  type tabla_t is array (0 to 3) of natural;
  constant E_TH  : tabla_t := (252, 224, 240,    0);
  constant E_TM  : tabla_t := (  4,  32,  16,  256);
  constant E_PF  : tabla_t := (  4,  32,   3,    3);
  constant E_CYC : tabla_t := (1968, 10368, 1681, 1921);
begin
  clk <= not clk after T/2;

  dut : entity work.sistema_vm
    generic map (LAT => 40)
    port map (clk => clk, rst => rst, patron => patron, n_tlb_hit => th,
              n_tlb_mis => tm, n_pf => pf, n_ciclos => cyc, listo => listo,
              dbg_ack => ack, dbg_vaddr => va, dbg_data => d);

  process (clk)
  begin
    if rising_edge(clk) then
      if ack = '1' then
        if to_integer(unsigned(d)) /= (5 * to_integer(unsigned(va)) + 1) mod 256 then
          err_datos <= err_datos + 1;
          report "ERROR de dato en la direccion virtual " & integer'image(to_integer(unsigned(va)))
            severity error;
        end if;
      end if;
    end if;
  end process;

  process
    variable errores : natural := 0;
  begin
    for p in 0 to 3 loop
      rst    <= '1';
      patron <= std_logic_vector(to_unsigned(p, 2));
      wait for 5 * T;
      wait until rising_edge(clk);
      rst <= '0';
      wait until listo = '1';
      wait for 2 * T;
      report "Patron " & integer'image(p) & ": TLB aciertos " & integer'image(to_integer(th)) &
             ", TLB fallos " & integer'image(to_integer(tm)) &
             ", fallos de pagina " & integer'image(to_integer(pf)) &
             ", ciclos " & integer'image(to_integer(cyc)) severity note;
      if to_integer(th) /= E_TH(p) or to_integer(tm) /= E_TM(p) or
         to_integer(pf) /= E_PF(p) or to_integer(cyc) /= E_CYC(p) then
        errores := errores + 1;
        report "ERROR: el patron " & integer'image(p) & " no da lo esperado" severity error;
      end if;
    end loop;
    if errores = 0 and err_datos = 0 then
      report "TODO CORRECTO: TLB, fallos de pagina y ciclos coinciden en los cuatro patrones" severity note;
    else
      report "FALLO: revisar los mensajes ERROR" severity failure;
    end if;
    wait;
  end process;
end architecture prueba;
