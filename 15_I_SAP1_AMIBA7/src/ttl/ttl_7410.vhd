-- ============================================================================
-- 7410 : 3 NAND de 3 entradas
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1A, 2=1B, 3=2A, 4=2B, 5=2C, 6=2Y, 8=3Y, 9=3A, 10=3B, 11=3C, 12=1Y, 13=1C
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_7410 is
    port (
        p1_1A        : in  std_logic;
        p2_1B        : in  std_logic;
        p3_2A        : in  std_logic;
        p4_2B        : in  std_logic;
        p5_2C        : in  std_logic;
        p6_2Y        : out std_logic;
        p8_3Y        : out std_logic;
        p9_3A        : in  std_logic;
        p10_3B       : in  std_logic;
        p11_3C       : in  std_logic;
        p12_1Y       : out std_logic;
        p13_1C       : in  std_logic
    );
end entity;

architecture rtl of ttl_7410 is
begin
    p12_1Y <= not (p1_1A and p2_1B and p13_1C);
    p6_2Y <= not (p3_2A and p4_2B and p5_2C);
    p8_3Y <= not (p9_3A and p10_3B and p11_3C);
end architecture;
