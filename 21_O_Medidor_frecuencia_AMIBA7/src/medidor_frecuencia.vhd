-- medidor_frecuencia.vhd : mide periodo y tiempo en alto de una senal externa
-- con el reloj de 50 MHz (medicion reciproca) y calcula:
--   f_cent   = frecuencia en centesimas de Hz = CLK_HZ * 100 / periodo
--   duty_dec = ciclo de trabajo en decimas de % = 1000 * alto / periodo
--   sin_senal = 1 si no llega un periodo completo en TIMEOUT_MS milisegundos.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity medidor_frecuencia is
  generic (
    CLK_HZ     : positive := 50_000_000;
    TIMEOUT_MS : positive := 3000
  );
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    sig       : in  std_logic;              -- entrada asincrona (CLK de la protoboard)
    sig_s     : out std_logic;              -- entrada ya sincronizada
    f_cent    : out unsigned(19 downto 0);  -- 0 a 999 999 (9999.99 Hz)
    duty_dec  : out unsigned(9 downto 0);   -- 0 a 999 (99.9 %)
    sin_senal : out std_logic;
    nuevo     : out std_logic               -- pulso: resultados nuevos
  );
end entity;

architecture rtl of medidor_frecuencia is
  constant T_MAX : positive := (CLK_HZ / 1000) * TIMEOUT_MS;
  constant K_F   : unsigned(39 downto 0) := resize(to_unsigned(CLK_HZ, 32) * to_unsigned(100, 8), 40);

  signal s0, s1, s2 : std_logic := '0';
  signal sube, baja : std_logic;
  signal cnt        : natural range 0 to T_MAX := 0;
  signal h_cap      : natural range 0 to T_MAX + 1 := 0;
  signal primero    : std_logic := '0';
  signal sin_r      : std_logic := '1';
  signal per        : unsigned(31 downto 0) := (others => '0');
  signal alt        : unsigned(31 downto 0) := (others => '0');
  signal ini_div    : std_logic := '0';
  signal div_d_num  : unsigned(39 downto 0);
  signal q_f, q_d   : unsigned(39 downto 0);
  signal listo_f    : std_logic;
  signal listo_d    : std_logic;
begin
  sube <= s1 and not s2;
  baja <= s2 and not s1;

  process(clk)
  begin
    if rising_edge(clk) then
      s0 <= sig; s1 <= s0; s2 <= s1;      -- sincronizador de 2 FF + flanco
      ini_div <= '0';
      if rst = '1' then
        cnt     <= 0;
        primero <= '0';
        sin_r   <= '1';
      else
        if sube = '1' then
          if primero = '1' then           -- termina un periodo completo
            per     <= to_unsigned(cnt + 1, 32);
            alt     <= to_unsigned(h_cap, 32);
            ini_div <= '1';
          end if;
          primero <= '1';
          cnt     <= 0;
        elsif cnt = T_MAX then            -- no llegan flancos
          primero <= '0';
          sin_r   <= '1';
        else
          cnt <= cnt + 1;
        end if;
        if baja = '1' then
          h_cap <= cnt + 1;               -- ciclos en alto
        end if;
        if listo_f = '1' then
          sin_r <= '0';
        end if;
      end if;
    end if;
  end process;

  div_d_num <= resize(alt * to_unsigned(1000, 10), 40);

  u_div_f : entity work.divisor_seq
    generic map (WN => 40, WD => 32)
    port map (clk => clk, rst => rst, inicio => ini_div, dividendo => K_F,
              divisor => per, cociente => q_f, listo => listo_f);

  u_div_d : entity work.divisor_seq
    generic map (WN => 40, WD => 32)
    port map (clk => clk, rst => rst, inicio => ini_div, dividendo => div_d_num,
              divisor => per, cociente => q_d, listo => listo_d);

  -- registra y recorta los resultados
  process(clk)
  begin
    if rising_edge(clk) then
      nuevo <= '0';
      if rst = '1' then
        f_cent   <= (others => '0');
        duty_dec <= (others => '0');
      elsif listo_f = '1' then
        if q_f > 999_999 then
          f_cent <= to_unsigned(999_999, 20);
        else
          f_cent <= q_f(19 downto 0);
        end if;
        if q_d > 999 then
          duty_dec <= to_unsigned(999, 10);
        else
          duty_dec <= q_d(9 downto 0);
        end if;
        nuevo <= '1';
      end if;
    end if;
  end process;

  sig_s     <= s1;
  sin_senal <= sin_r;
end architecture;
