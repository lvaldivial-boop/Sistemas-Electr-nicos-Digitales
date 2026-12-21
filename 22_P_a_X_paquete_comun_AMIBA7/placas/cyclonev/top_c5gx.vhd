-- top_c5gx.vhd : envoltura de la Cyclone V GX Starter Kit (5CGXFC5C6F27C7,
-- Quartus Prime Lite 18.1 o posterior) para las practicas P a W.
--   KEY0 = reset, KEY1 = paso, KEY2 = aux (activos en bajo en la tarjeta)
--   SW7..SW0 -> sw             LEDR7..LEDR0 <- led
--   LEDR9 <- alarma             LEDR8 <- latido
--   HEX3..HEX0 <- hex(15..0)    UART_TX / UART_RX: puente UART-USB de la tarjeta
-- Recuerda (sesion 7): para la terminal se desconecta el USB-Blaster y se
-- conecta el cable del conector UART to USB.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_c5gx is
  port (CLOCK_50 : in  std_logic;
        KEY      : in  std_logic_vector(3 downto 0);
        SW       : in  std_logic_vector(9 downto 0);
        LEDR     : out std_logic_vector(9 downto 0);
        HEX0, HEX1, HEX2, HEX3 : out std_logic_vector(6 downto 0);
        UART_TX  : out std_logic;
        UART_RX  : in  std_logic);
end entity;

architecture rtl of top_c5gx is
  signal clk : std_logic;
  signal rst_b, paso, aux, rst : std_logic;
  signal kn0, kn1, kn2 : std_logic;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal hex : std_logic_vector(15 downto 0);
  signal led : std_logic_vector(7 downto 0);
  signal alarma : std_logic;
  signal por : natural range 0 to 65535 := 0;
  signal lat : unsigned(25 downto 0) := (others => '0');
begin
  clk <= CLOCK_50;
  kn0 <= not KEY(0);
  kn1 <= not KEY(1);
  kn2 <= not KEY(2);
  u_r : entity work.antirrebote port map (clk => clk, x => kn0, y => rst_b);
  u_p : entity work.antirrebote port map (clk => clk, x => kn1, y => paso);
  u_a : entity work.antirrebote port map (clk => clk, x => kn2, y => aux);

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
              uart_rx => UART_RX, uart_tx => UART_TX,
              led => led, hex => hex, alarma => alarma,
              lcd1 => open, lcd2 => open);

  LEDR <= alarma & std_logic(lat(25)) & led;

  u_h0 : entity work.hex7seg port map (h => hex(3 downto 0),   seg => HEX0);
  u_h1 : entity work.hex7seg port map (h => hex(7 downto 4),   seg => HEX1);
  u_h2 : entity work.hex7seg port map (h => hex(11 downto 8),  seg => HEX2);
  u_h3 : entity work.hex7seg port map (h => hex(15 downto 12), seg => HEX3);
end architecture;
