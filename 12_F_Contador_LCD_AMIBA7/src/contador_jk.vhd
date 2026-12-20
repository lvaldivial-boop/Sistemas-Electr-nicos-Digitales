-- contador_jk.vhd : contador ascendente de 7 bits con flip-flops JK (traduccion de contador_JK.tdf).
-- En el original: J = K = VCC (cada FF conmuta), q[0].clk = !reloj, q[i].clk = !q[i-1]  (contador de rizo).
--   RIPPLE = true  : estructura identica al original (relojes en cascada). Es didactica, pero en una FPGA
--                    genera relojes derivados de la logica; Vivado avisa y no se recomienda para disenos reales.
--   RIPPLE = false : version sincrona equivalente (un solo reloj de 50 MHz): cuenta en cada flanco de
--                    BAJADA de "reloj", que es el mismo momento en que conmuta q[0] en el original.
-- Ambas dan la misma secuencia de conteo en q (0, 1, 2, ... 127, 0, ...).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity contador_jk is
  generic (RIPPLE : boolean := false);
  port (
    clk   : in  std_logic;                      -- reloj rapido (50 MHz); solo lo usa la version sincrona
    reloj : in  std_logic;                      -- reloj lento: la salida "pulso" del segundero
    rst   : in  std_logic := '0';               -- agregado: pone el conteo en 0
    q     : out std_logic_vector(6 downto 0)
  );
end entity;

architecture rtl of contador_jk is
begin
  g_rizo : if RIPPLE generate
    signal qi  : std_logic_vector(6 downto 0) := (others => '0');
    signal clk_i : std_logic_vector(6 downto 0);
  begin
    clk_i(0) <= not reloj;
    g : for i in 1 to 6 generate
      clk_i(i) <= not qi(i - 1);
    end generate;
    g_ff : for i in 0 to 6 generate
      process (clk_i(i), rst)                   -- FF JK con J = K = 1: conmuta; clear asincrono
      begin
        if rst = '1' then
          qi(i) <= '0';
        elsif rising_edge(clk_i(i)) then
          qi(i) <= not qi(i);
        end if;
      end process;
    end generate;
    q <= qi;
  end generate;

  g_sinc : if not RIPPLE generate
    signal cnt  : unsigned(6 downto 0) := (others => '0');
    signal prev : std_logic := '0';
  begin
    process (clk)
    begin
      if rising_edge(clk) then
        prev <= reloj;
        if rst = '1' then
          cnt <= (others => '0');
        elsif prev = '1' and reloj = '0' then   -- flanco de bajada de reloj
          cnt <= cnt + 1;
        end if;
      end if;
    end process;
    q <= std_logic_vector(cnt);
  end generate;
end architecture;
