-- ============================================================================
-- LEDs verdes de estado (Cyclone V GX Starter Kit)
--   ledg(5..0) = contador en anillo T6..T1
--   ledg(6)    = nivel del reloj SAP-1
--   ledg(7)    = HLT
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity status_leds is
    port (
        t_ring  : in  std_logic_vector(5 downto 0);
        clk_lvl : in  std_logic;
        halted  : in  std_logic;
        ledg    : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of status_leds is
begin
    ledg <= halted & clk_lvl & t_ring;
end architecture;
