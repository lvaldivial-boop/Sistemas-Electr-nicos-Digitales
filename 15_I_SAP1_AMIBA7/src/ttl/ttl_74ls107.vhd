-- ============================================================================
-- 74LS107 : 2 flip-flops JK maestro-esclavo (flanco negativo)
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=1J, 2=1Qn, 3=1Q, 4=1K, 5=2Q, 6=2Qn, 8=2J, 9=2CLK, 10=2CLRn, 11=2K, 12=1CLK, 13=1CLRn
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74ls107 is
    port (
        p1_1J        : in  std_logic;
        p2_1Qn       : out std_logic;
        p3_1Q        : out std_logic;
        p4_1K        : in  std_logic;
        p5_2Q        : out std_logic;
        p6_2Qn       : out std_logic;
        p8_2J        : in  std_logic;
        p9_2CLK      : in  std_logic;
        p10_2CLRn    : in  std_logic;
        p11_2K       : in  std_logic;
        p12_1CLK     : in  std_logic;
        p13_1CLRn    : in  std_logic
    );
end entity;

architecture rtl of ttl_74ls107 is
begin
    ff1 : block
        signal q : std_logic := '0';
    begin
        process (p12_1CLK, p13_1CLRn)
        begin
            if p13_1CLRn = '0' then
                q <= '0';
            elsif falling_edge(p12_1CLK) then
                if p1_1J = '1' and p4_1K = '1' then q <= not q;
                elsif p1_1J = '1' then q <= '1';
                elsif p4_1K = '1' then q <= '0';
                end if;
            end if;
        end process;
        p3_1Q <= q;
        p2_1Qn <= not q;
    end block;
    ff2 : block
        signal q : std_logic := '0';
    begin
        process (p9_2CLK, p10_2CLRn)
        begin
            if p10_2CLRn = '0' then
                q <= '0';
            elsif falling_edge(p9_2CLK) then
                if p8_2J = '1' and p11_2K = '1' then q <= not q;
                elsif p8_2J = '1' then q <= '1';
                elsif p11_2K = '1' then q <= '0';
                end if;
            end if;
        end process;
        p5_2Q <= q;
        p6_2Qn <= not q;
    end block;
end architecture;
