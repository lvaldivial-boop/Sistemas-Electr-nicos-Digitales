-- amiba7_s12_top.vhd : SESION 12 (integrador UART + memoria) en la AMIBA 7.
-- Comandos por terminal (115200 8N1): T, 0..3, F, S, R<dir>, W<dir>,<dato>, ?  (ver mem_uart.vhd).
-- Memoria BRAM de 64K x 16: direcciones validas 0000..FFFF (R/W con mas de 4 digitos se truncan a 16 bits).
-- PB1 = reset.  LED0 = prueba en curso, LED1 = PASS, LED2 = FAIL, LED[7:3] = errores (5 bits bajos).
library ieee;
use ieee.std_logic_1164.all;

entity amiba7_s12_top is
  port (
    CLK50   : in  std_logic;
    PB      : in  std_logic_vector(4 downto 0);
    LED     : out std_logic_vector(7 downto 0);
    UART_RX : in  std_logic;
    UART_TX : out std_logic
  );
end entity;

architecture rtl of amiba7_s12_top is
  signal key  : std_logic_vector(0 downto 0);
  signal ledr : std_logic_vector(9 downto 0);
  signal ledg : std_logic_vector(2 downto 0);
begin
  key(0) <= not PB(0);

  u : entity work.mem_uart
    port map (CLOCK_50 => CLK50, KEY => key, LEDR => ledr, LEDG => ledg,
              UART_RX => UART_RX, UART_TX => UART_TX);

  LED <= ledr(4 downto 0) & ledg(2) & ledg(1) & ledg(0);
end architecture;
