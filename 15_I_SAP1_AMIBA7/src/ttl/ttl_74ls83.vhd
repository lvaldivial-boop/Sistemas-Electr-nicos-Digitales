-- ============================================================================
-- 74LS83 : sumador completo de 4 bits
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=A4, 2=S3, 3=A3, 4=B3, 6=S2, 7=B2, 8=A2, 9=S1, 10=A1, 11=B1, 13=C0, 14=C4, 15=S4, 16=B4
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74ls83 is
    port (
        p1_A4        : in  std_logic;
        p2_S3        : out std_logic;
        p3_A3        : in  std_logic;
        p4_B3        : in  std_logic;
        p6_S2        : out std_logic;
        p7_B2        : in  std_logic;
        p8_A2        : in  std_logic;
        p9_S1        : out std_logic;
        p10_A1       : in  std_logic;
        p11_B1       : in  std_logic;
        p13_C0       : in  std_logic;
        p14_C4       : out std_logic;
        p15_S4       : out std_logic;
        p16_B4       : in  std_logic
    );
end entity;

architecture rtl of ttl_74ls83 is
begin
    b_sum : block
        signal r : unsigned(4 downto 0);
    begin
        r <= unsigned'('0' & p1_A4 & p3_A3 & p8_A2 & p10_A1) + unsigned'('0' & p16_B4 & p4_B3 & p7_B2 & p11_B1)
             + unsigned'("0000" & p13_C0);
        p15_S4 <= r(3); p2_S3 <= r(2); p6_S2 <= r(1); p9_S1 <= r(0); p14_C4 <= r(4);
    end block;
end architecture;
