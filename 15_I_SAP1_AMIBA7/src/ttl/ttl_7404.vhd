-- ============================================================================
-- 7404 : 6 inversores
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1A, 2=1Y, 3=2A, 4=2Y, 5=3A, 6=3Y, 8=4Y, 9=4A, 10=5Y, 11=5A, 12=6Y, 13=6A
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_7404 is
    port (
        p1_1A        : in  std_logic;
        p2_1Y        : out std_logic;
        p3_2A        : in  std_logic;
        p4_2Y        : out std_logic;
        p5_3A        : in  std_logic;
        p6_3Y        : out std_logic;
        p8_4Y        : out std_logic;
        p9_4A        : in  std_logic;
        p10_5Y       : out std_logic;
        p11_5A       : in  std_logic;
        p12_6Y       : out std_logic;
        p13_6A       : in  std_logic
    );
end entity;

architecture rtl of ttl_7404 is
begin
    p2_1Y <= not p1_1A;
    p4_2Y <= not p3_2A;
    p6_3Y <= not p5_3A;
    p8_4Y <= not p9_4A;
    p10_5Y <= not p11_5A;
    p12_6Y <= not p13_6A;
end architecture;
