-- cache_top.vhd  (Z.1)  Cyclone V GX Starter Kit
-- KEY[0] (activo en bajo) reinicia y, al soltarlo, corre el patron de SW[1..0].
-- SW[3..2] elige que se ve en LEDR[7..0]:
--   00 aciertos   01 fallos   10 tasa de aciertos en %   11 ciclos / 16
-- LEDG[0] se enciende al terminar las 256 lecturas.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cache_top is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(0 downto 0);
    SW       : in  std_logic_vector(3 downto 0);
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity cache_top;

architecture rtl of cache_top is
  signal rst_s1, rst : std_logic := '1';
  signal h, m, c : unsigned(15 downto 0);
  signal tasa    : unsigned(23 downto 0);
  signal fin     : std_logic;

  -- 256 fallos no caben en 8 LED: se muestra 255 (todos encendidos)
  function sat8(x : unsigned(15 downto 0)) return std_logic_vector is
  begin
    if x > 255 then
      return x"FF";
    else
      return std_logic_vector(x(7 downto 0));
    end if;
  end function;
begin
  process (CLOCK_50)                     -- sincronizador del reset
  begin
    if rising_edge(CLOCK_50) then
      rst_s1 <= not KEY(0);
      rst    <= rst_s1;
    end if;
  end process;

  u_sis : entity work.sistema_cache
    generic map (LAT => 8)
    port map (clk => CLOCK_50, rst => rst, patron => SW(1 downto 0),
              aciertos => h, fallos => m, ciclos => c, listo => fin,
              dbg_ack => open, dbg_addr => open, dbg_data => open);

  tasa <= resize(h * to_unsigned(100, 8), 24);          -- aciertos*100, entre 256

  with SW(3 downto 2) select
    LEDR <= sat8(h)                             when "00",
            sat8(m)                             when "01",
            std_logic_vector(tasa(15 downto 8)) when "10",
            std_logic_vector(c(11 downto 4))    when others;
  LEDG(0) <= fin;
end architecture rtl;
