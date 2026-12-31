-- uart_pc.vhd (prueba de eco por cable): UART_TX <= UART_RX.
-- Todo lo que escribas en PuTTY debe regresar a la pantalla.
-- No usa uart_tx.vhd. Mantiene los puertos para reutilizar el .qsf de pines.
library ieee;
use ieee.std_logic_1164.all;

entity uart_loop is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(1 downto 0);
    SW       : in  std_logic_vector(7 downto 0);
    UART_RX  : in  std_logic;
    UART_TX  : out std_logic;
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity;

architecture rtl of uart_loop is
begin
  UART_TX <= UART_RX;      -- eco directo
  LEDR    <= SW;
  LEDG(0) <= UART_RX;      -- LED verde encendido en reposo (linea en '1')
end architecture;
