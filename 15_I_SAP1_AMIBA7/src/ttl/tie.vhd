-- Niveles fijos para entradas no usadas (equivale a +5 V y tierra del protoboard)
library ieee;
use ieee.std_logic_1164.all;

entity tie is
    port (gnd : out std_logic; vcc : out std_logic);
end entity;

architecture rtl of tie is
begin
    gnd <= '0';
    vcc <= '1';
end architecture;
