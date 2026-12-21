-- ============================================================================
-- 74LS157 : multiplexor 2 a 1 de 4 bits
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=S, 2=1A, 3=1B, 4=1Y, 5=2A, 6=2B, 7=2Y, 9=3Y, 10=3B, 11=3A, 12=4Y, 13=4B, 14=4A, 15=Gn
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74ls157 is
    port (
        p1_S         : in  std_logic;
        p2_1A        : in  std_logic;
        p3_1B        : in  std_logic;
        p4_1Y        : out std_logic;
        p5_2A        : in  std_logic;
        p6_2B        : in  std_logic;
        p7_2Y        : out std_logic;
        p9_3Y        : out std_logic;
        p10_3B       : in  std_logic;
        p11_3A       : in  std_logic;
        p12_4Y       : out std_logic;
        p13_4B       : in  std_logic;
        p14_4A       : in  std_logic;
        p15_Gn       : in  std_logic
    );
end entity;

architecture rtl of ttl_74ls157 is
begin
    p4_1Y <= '0' when p15_Gn = '1' else p3_1B when p1_S = '1' else p2_1A;
    p7_2Y <= '0' when p15_Gn = '1' else p6_2B when p1_S = '1' else p5_2A;
    p9_3Y <= '0' when p15_Gn = '1' else p10_3B when p1_S = '1' else p11_3A;
    p12_4Y <= '0' when p15_Gn = '1' else p13_4B when p1_S = '1' else p14_4A;
end architecture;
