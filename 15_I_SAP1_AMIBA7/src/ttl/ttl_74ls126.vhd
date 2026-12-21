-- ============================================================================
-- 74LS126 : 4 buffers de tres estados (OE activo en alto)
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1OE, 2=1A, 3=1Y, 4=2OE, 5=2A, 6=2Y, 8=3Y, 9=3A, 10=3OE, 11=4Y, 12=4A, 13=4OE
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74ls126 is
    port (
        p1_1OE       : in  std_logic;
        p2_1A        : in  std_logic;
        p3_1Y        : out std_logic;
        p4_2OE       : in  std_logic;
        p5_2A        : in  std_logic;
        p6_2Y        : out std_logic;
        p8_3Y        : out std_logic;
        p9_3A        : in  std_logic;
        p10_3OE      : in  std_logic;
        p11_4Y       : out std_logic;
        p12_4A       : in  std_logic;
        p13_4OE      : in  std_logic
    );
end entity;

architecture rtl of ttl_74ls126 is
begin
    p3_1Y <= p2_1A when p1_1OE = '1' else 'Z';
    p6_2Y <= p5_2A when p4_2OE = '1' else 'Z';
    p8_3Y <= p9_3A when p10_3OE = '1' else 'Z';
    p11_4Y <= p12_4A when p13_4OE = '1' else 'Z';
end architecture;
