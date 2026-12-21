-- ============================================================================
-- 74189 : RAM 16x4 con salidas invertidas de tres estados
-- Modelo funcional con los numeros de pin del chip real (p<pin>_<nombre>).
-- Pines: 1=A0, 2=MEn, 3=WEn, 4=D1, 5=Q1n, 6=D2, 7=Q2n, 9=Q3n, 10=D3, 11=Q4n, 12=D4, 13=A3, 14=A2, 15=A1
-- (VCC = 14/16 y GND = 7/8 no se modelan)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ttl_74189 is
    port (
        p1_A0        : in  std_logic;
        p2_MEn       : in  std_logic;
        p3_WEn       : in  std_logic;
        p4_D1        : in  std_logic;
        p5_Q1n       : out std_logic;
        p6_D2        : in  std_logic;
        p7_Q2n       : out std_logic;
        p9_Q3n       : out std_logic;
        p10_D3       : in  std_logic;
        p11_Q4n      : out std_logic;
        p12_D4       : in  std_logic;
        p13_A3       : in  std_logic;
        p14_A2       : in  std_logic;
        p15_A1       : in  std_logic
    );
end entity;

architecture rtl of ttl_74189 is
begin
    b_ram : block
        type mem_t is array (0 to 15) of std_logic_vector(1 to 4);
        signal mem : mem_t := (others => (others => '0'));
        signal a : natural range 0 to 15;
        signal q : std_logic_vector(1 to 4);
        signal oe : std_logic;
    begin
        a <= to_integer(unsigned'(p13_A3 & p14_A2 & p15_A1 & p1_A0));
        -- escritura: el dato queda guardado al terminar el pulso WE' con ME' = 0
        process (p3_WEn)
        begin
            if rising_edge(p3_WEn) then
                if p2_MEn = '0' then
                    mem(a) <= p4_D1 & p6_D2 & p10_D3 & p12_D4;
                end if;
            end if;
        end process;
        q  <= mem(a);
        oe <= (not p2_MEn) and p3_WEn;
        -- salidas INVERTIDAS (complemento del dato guardado)
        p5_Q1n  <= not q(1) when oe = '1' else 'Z';
        p7_Q2n  <= not q(2) when oe = '1' else 'Z';
        p9_Q3n  <= not q(3) when oe = '1' else 'Z';
        p11_Q4n <= not q(4) when oe = '1' else 'Z';
    end block;
end architecture;
