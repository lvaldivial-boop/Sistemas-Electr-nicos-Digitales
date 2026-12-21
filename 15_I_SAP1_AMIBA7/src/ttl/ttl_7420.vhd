-- ============================================================================
-- 7420 : 2 NAND de 4 entradas
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1A, 2=1B, 4=1C, 5=1D, 6=1Y, 8=2Y, 9=2A, 10=2B, 12=2C, 13=2D
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_7420 is
    port (
        p1_1A        : in  std_logic;
        p2_1B        : in  std_logic;
        p4_1C        : in  std_logic;
        p5_1D        : in  std_logic;
        p6_1Y        : out std_logic;
        p8_2Y        : out std_logic;
        p9_2A        : in  std_logic;
        p10_2B       : in  std_logic;
        p12_2C       : in  std_logic;
        p13_2D       : in  std_logic
    );
end entity;

architecture rtl of ttl_7420 is
begin
    p6_1Y <= not (p1_1A and p2_1B and p4_1C and p5_1D);
    p8_2Y <= not (p9_2A and p10_2B and p12_2C and p13_2D);
end architecture;
