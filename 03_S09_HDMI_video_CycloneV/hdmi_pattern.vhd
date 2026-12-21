-- hdmi_pattern.vhd : top-level. Patrones de video 640x480 por el HDMI TX.
-- Reloj de pixel = 50 MHz / 2 = 25 MHz (sin PLL). Los datos cambian en el
-- flanco de CLOCK_50 con t = '1' y el reloj de pixel sube medio periodo
-- despues, en el centro de la ventana de datos validos.
--   KEY[0] reset (activo en bajo)   SW[9:0] y KEY[3:1] ver video_gen.vhd
--   LEDG[0] transmisor configurado  LEDG[1] error de ACK en I2C
library ieee;
use ieee.std_logic_1164.all;

entity hdmi_pattern is
  port (
    CLOCK_50    : in    std_logic;
    KEY         : in    std_logic_vector(3 downto 0);
    SW          : in    std_logic_vector(9 downto 0);
    HDMI_TX_CLK : out   std_logic;
    HDMI_TX_D   : out   std_logic_vector(23 downto 0);
    HDMI_TX_DE  : out   std_logic;
    HDMI_TX_HS  : out   std_logic;
    HDMI_TX_VS  : out   std_logic;
    I2C_SCL     : out   std_logic;
    I2C_SDA     : inout std_logic;
    LEDR        : out   std_logic_vector(9 downto 0);
    LEDG        : out   std_logic_vector(1 downto 0)
  );
end entity;

architecture rtl of hdmi_pattern is
  signal t        : std_logic := '0';
  signal clk_o    : std_logic := '0';
  signal cfg_done : std_logic;
  signal cfg_err  : std_logic;
begin
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      t     <= not t;
      clk_o <= not t;                 -- sube en el ciclo con t = '0'
    end if;
  end process;
  HDMI_TX_CLK <= clk_o;

  u_cfg : entity work.hdmi_cfg
    port map (clk => CLOCK_50, rst_n => KEY(0), scl => I2C_SCL, sda => I2C_SDA,
              done => cfg_done, ack_err => cfg_err);

  u_vid : entity work.video_gen
    port map (clk => CLOCK_50, rst_n => KEY(0), en => t, sw => SW, key => KEY(3 downto 1),
              hs => HDMI_TX_HS, vs => HDMI_TX_VS, de => HDMI_TX_DE, rgb => HDMI_TX_D);

  LEDR    <= SW;
  LEDG(0) <= cfg_done;
  LEDG(1) <= cfg_err;
end architecture;
