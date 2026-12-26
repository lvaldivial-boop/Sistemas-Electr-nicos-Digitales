-- tb_cache.vhd  (Z.1)
-- Corre los cuatro patrones con LAT = 8 y compara aciertos, fallos y ciclos
-- con los valores calculados en el previo. Ademas revisa cada byte leido:
-- debe valer (7*a + 3) mod 256.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_cache is
end entity tb_cache;

architecture prueba of tb_cache is
  constant T : time := 20 ns;                       -- reloj de 50 MHz
  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal patron : std_logic_vector(1 downto 0) := "00";
  signal h, m, c : unsigned(15 downto 0);
  signal listo, ack : std_logic;
  signal addr   : std_logic_vector(9 downto 0);
  signal data   : std_logic_vector(7 downto 0);
  signal err_datos : natural := 0;

  type tabla_t is array (0 to 3) of natural;
  -- valores esperados (previo, punto 3)
  constant E_HIT  : tabla_t := (192, 240,    0,  192);
  constant E_MISS : tabla_t := ( 64,  16,  256,   64);
  constant E_CYC  : tabla_t := (1152, 672, 3072, 1152);
begin
  clk <= not clk after T/2;

  dut : entity work.sistema_cache
    generic map (LAT => 8)
    port map (clk => clk, rst => rst, patron => patron, aciertos => h,
              fallos => m, ciclos => c, listo => listo,
              dbg_ack => ack, dbg_addr => addr, dbg_data => data);

  -- comprobador de datos
  process (clk)
    variable esperado : natural;
  begin
    if rising_edge(clk) then
      if ack = '1' then
        esperado := (7 * to_integer(unsigned(addr)) + 3) mod 256;
        if to_integer(unsigned(data)) /= esperado then
          err_datos <= err_datos + 1;
          report "ERROR de dato en la direccion " & integer'image(to_integer(unsigned(addr)))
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
      report "Patron " & integer'image(p) & ": aciertos " & integer'image(to_integer(h)) &
             ", fallos " & integer'image(to_integer(m)) &
             ", ciclos " & integer'image(to_integer(c)) severity note;
      if to_integer(h) /= E_HIT(p) or to_integer(m) /= E_MISS(p) or to_integer(c) /= E_CYC(p) then
        errores := errores + 1;
        report "ERROR: el patron " & integer'image(p) & " no da lo esperado" severity error;
      end if;
    end loop;
    if errores = 0 and err_datos = 0 then
      report "TODO CORRECTO: los cuatro patrones dan los aciertos, fallos y ciclos esperados" severity note;
    else
      report "FALLO: revisar los mensajes ERROR" severity failure;
    end if;
    wait;
  end process;
end architecture prueba;
