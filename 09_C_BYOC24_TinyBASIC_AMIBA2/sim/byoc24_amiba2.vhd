-- =====================================================================
-- Nivel superior para la tarjeta Amiba 2 (Spartan 6)
--   - CLK50   : cristal de 50 MHz
--   - BTN_RST : reset del CPU = push button PB1 (pin L1, da '1' al presionar)
--   - SW_RUN  : switch S1 (pin M1), '1' = el CPU corre
--   - UART_RX / UART_TX : FT2232H canal B (pines K3 / K1), 115200 8N1
--   - LED(7..0): registro A del CPU en los LED RGB (color rojo)
-- Ajusta las polaridades con los generics si tus botones/LEDs son
-- activos en bajo. Los pines se asignan en amiba2.ucf.
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;

entity byoc24_amiba2 is
  generic (
    RST_ACTIVE_LOW : boolean := false;   -- PB1 de la Amiba 2 es pull-down: '1' al presionar
    LED_ACTIVE_LOW : boolean := false    -- los LED RGB encienden con '1'
  );
  port (
    CLK50   : in  std_logic;
    BTN_RST : in  std_logic;
    SW_RUN  : in  std_logic;
    UART_RX : in  std_logic;             -- dato que llega de la PC
    UART_TX : out std_logic;             -- dato que va a la PC
    LED     : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of byoc24_amiba2 is
  signal reset_n : std_logic;
  signal areg    : std_logic_vector(7 downto 0);
begin
  -- el nucleo espera RESET = '0' para reiniciar (igual que el original)
  reset_n <= BTN_RST when RST_ACTIVE_LOW else not BTN_RST;

  cpu : entity work.byoc24_core
    generic map (CLKS_PER_BIT => 434)    -- 50 MHz / 115200
    port map (
      CLOCK  => CLK50,
      RESET  => reset_n,
      RUN    => SW_RUN,
      SerIn  => UART_RX,
      SerOut => UART_TX,
      AReg32 => areg
    );

  LED <= not areg when LED_ACTIVE_LOW else areg;
end architecture;
