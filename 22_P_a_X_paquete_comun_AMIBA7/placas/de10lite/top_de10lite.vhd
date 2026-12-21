-- top_de10lite.vhd : envoltura de la DE10-Lite (MAX 10 10M50DAF484C7G,
-- Quartus Prime Lite 18.1 o posterior) para las practicas P a W.
--   KEY0 = reset, KEY1 = paso (activos en bajo en la tarjeta)
--   SW9 = aux: subirlo equivale a presionar aux (la tarjeta solo tiene 2 botones)
--   SW7..SW0 -> sw            LEDR7..LEDR0 <- led
--   LEDR9 <- alarma            LEDR8 <- latido (1 Hz aprox.)
--   HEX3..HEX0 <- hex(15..0)   HEX5 y HEX4 apagados
--   La DE10-Lite NO tiene convertidor USB-serial: la UART sale por el header
--   GPIO (GPIO_0 = TX, GPIO_1 = RX) hacia un adaptador USB-serial de 3.3 V.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_de10lite is
  port (MAX10_CLK1_50 : in  std_logic;
        KEY  : in  std_logic_vector(1 downto 0);
        SW   : in  std_logic_vector(9 downto 0);
        LEDR : out std_logic_vector(9 downto 0);
        HEX0, HEX1, HEX2, HEX3, HEX4, HEX5 : out std_logic_vector(7 downto 0);
        GPIO_TX : out std_logic;
        GPIO_RX : in  std_logic);
end entity;

architecture rtl of top_de10lite is
  signal clk : std_logic;
  signal rst_b, paso, aux, rst : std_logic;
  signal kn0, kn1 : std_logic;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal hex : std_logic_vector(15 downto 0);
  signal led : std_logic_vector(7 downto 0);
  signal alarma : std_logic;
  signal por : natural range 0 to 65535 := 0;
  signal lat : unsigned(25 downto 0) := (others => '0');
  signal s0, s1, s2, s3 : std_logic_vector(6 downto 0);
begin
  clk <= MAX10_CLK1_50;
  kn0 <= not KEY(0);
  kn1 <= not KEY(1);
  u_r : entity work.antirrebote port map (clk => clk, x => kn0,   y => rst_b);
  u_p : entity work.antirrebote port map (clk => clk, x => kn1,   y => paso);
  u_a : entity work.antirrebote port map (clk => clk, x => SW(9), y => aux);

  process(clk)
  begin
    if rising_edge(clk) then
      sw_s1 <= SW(7 downto 0); sw_s2 <= sw_s1;
      if por /= 65535 then por <= por + 1; end if;
      lat <= lat + 1;
    end if;
  end process;
  rst <= '1' when rst_b = '1' or por /= 65535 else '0';

  u_n : entity work.nucleo
    port map (clk => clk, rst => rst, sw => sw_s2, paso => paso, aux => aux,
              uart_rx => GPIO_RX, uart_tx => GPIO_TX,
              led => led, hex => hex, alarma => alarma,
              lcd1 => open, lcd2 => open);

  LEDR <= alarma & std_logic(lat(25)) & led;

  u_h0 : entity work.hex7seg port map (h => hex(3 downto 0),   seg => s0);
  u_h1 : entity work.hex7seg port map (h => hex(7 downto 4),   seg => s1);
  u_h2 : entity work.hex7seg port map (h => hex(11 downto 8),  seg => s2);
  u_h3 : entity work.hex7seg port map (h => hex(15 downto 12), seg => s3);
  HEX0 <= '1' & s0;                 -- bit 7 = punto, activo en bajo
  HEX1 <= '1' & s1;
  HEX2 <= '1' & s2;
  HEX3 <= '1' & s3;
  HEX4 <= (others => '1');
  HEX5 <= (others => '1');
end architecture;
