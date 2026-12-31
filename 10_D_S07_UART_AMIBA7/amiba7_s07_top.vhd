-- amiba7_s07_top.vhd : SESION 7 (UART) en la AMIBA 7 (Spartan-7 XC7S25CSGA225-1)
-- Envuelve los tops de la tarjeta Cyclone V sin modificarlos.
--   VARIANTE = 0 : lazo por cable  (UART_TX <= UART_RX). Primera prueba del cable USB/FTDI.
--   VARIANTE = 1 : envia 'A' cada 0.5 s. Prueba solo el transmisor.
--   VARIANTE = 2 : eco + envio manual (PB2 envia SW[7:0]); LED[7:0] = ultimo byte recibido.
-- PB1 = reset. PB2 = enviar (variante 2). LED[7:0] = SW (variantes 0, 1) o ultimo byte (2).
library ieee;
use ieee.std_logic_1164.all;

entity amiba7_s07_top is
  generic (VARIANTE : integer := 2);
  port (
    CLK50   : in  std_logic;
    PB      : in  std_logic_vector(4 downto 0);   -- PB1..PB5 (activos en alto)
    SW      : in  std_logic_vector(7 downto 0);
    LED     : out std_logic_vector(7 downto 0);
    UART_RX : in  std_logic;                      -- hacia la FPGA (TX del FTDI)
    UART_TX : out std_logic                       -- desde la FPGA (RX del FTDI)
  );
end entity;

architecture rtl of amiba7_s07_top is
  signal key  : std_logic_vector(1 downto 0);
  signal ledg : std_logic_vector(0 downto 0);
begin
  key <= not PB(1 downto 0);                      -- los tops originales usan KEY activo en bajo

  g0 : if VARIANTE = 0 generate
    u : entity work.uart_loop
      port map (CLOCK_50 => CLK50, KEY => key, SW => SW, UART_RX => UART_RX,
                UART_TX => UART_TX, LEDR => LED, LEDG => ledg);
  end generate;
  g1 : if VARIANTE = 1 generate
    u : entity work.uart_auto
      port map (CLOCK_50 => CLK50, KEY => key, SW => SW,
                UART_TX => UART_TX, LEDR => LED, LEDG => ledg);
  end generate;
  g2 : if VARIANTE = 2 generate
    u : entity work.uart_eco
      port map (CLOCK_50 => CLK50, KEY => key, SW => SW, UART_RX => UART_RX,
                UART_TX => UART_TX, LEDR => LED, LEDG => ledg);
  end generate;
end architecture;
