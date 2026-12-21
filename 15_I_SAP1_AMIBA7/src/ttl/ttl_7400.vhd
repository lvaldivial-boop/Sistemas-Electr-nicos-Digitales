-- ============================================================================
-- 7400 : 4 NAND de 2 entradas
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1A, 2=1B, 3=1Y, 4=2A, 5=2B, 6=2Y, 8=3Y, 9=3A, 10=3B, 11=4Y, 12=4A, 13=4B
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_7400 is
    port (
        p1_1A        : in  std_logic;
        p2_1B        : in  std_logic;
        p3_1Y        : out std_logic;
        p4_2A        : in  std_logic;
        p5_2B        : in  std_logic;
        p6_2Y        : out std_logic;
        p8_3Y        : out std_logic;
        p9_3A        : in  std_logic;
        p10_3B       : in  std_logic;
        p11_4Y       : out std_logic;
        p12_4A       : in  std_logic;
        p13_4B       : in  std_logic
    );
end entity;

architecture rtl of ttl_7400 is
begin
    p3_1Y <= p1_1A nand p2_1B;
    p6_2Y <= p4_2A nand p5_2B;
    p8_3Y <= p9_3A nand p10_3B;
    p11_4Y <= p12_4A nand p13_4B;
end architecture;
