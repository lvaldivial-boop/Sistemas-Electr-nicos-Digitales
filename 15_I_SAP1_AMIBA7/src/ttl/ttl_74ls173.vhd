-- ============================================================================
-- 74LS173 : registro de 4 bits con salidas de tres estados
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=M, 2=N, 3=Q1, 4=Q2, 5=Q3, 6=Q4, 7=CLK, 9=G1n, 10=G2n, 11=D4, 12=D3, 13=D2, 14=D1, 15=CLR
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74ls173 is
    port (
        p1_M         : in  std_logic;
        p2_N         : in  std_logic;
        p3_Q1        : out std_logic;
        p4_Q2        : out std_logic;
        p5_Q3        : out std_logic;
        p6_Q4        : out std_logic;
        p7_CLK       : in  std_logic;
        p9_G1n       : in  std_logic;
        p10_G2n      : in  std_logic;
        p11_D4       : in  std_logic;
        p12_D3       : in  std_logic;
        p13_D2       : in  std_logic;
        p14_D1       : in  std_logic;
        p15_CLR      : in  std_logic
    );
end entity;

architecture rtl of ttl_74ls173 is
begin
    b_reg : block
        signal q : std_logic_vector(1 to 4) := (others => '0');
        signal oe : std_logic;
    begin
        process (p7_CLK, p15_CLR)
        begin
            if p15_CLR = '1' then
                q <= (others => '0');
            elsif rising_edge(p7_CLK) then
                if p9_G1n = '0' and p10_G2n = '0' then
                    q <= p14_D1 & p13_D2 & p12_D3 & p11_D4;
                end if;
            end if;
        end process;
        oe <= not (p1_M or p2_N);
        p3_Q1 <= q(1) when oe = '1' else 'Z';
        p4_Q2 <= q(2) when oe = '1' else 'Z';
        p5_Q3 <= q(3) when oe = '1' else 'Z';
        p6_Q4 <= q(4) when oe = '1' else 'Z';
    end block;
end architecture;
