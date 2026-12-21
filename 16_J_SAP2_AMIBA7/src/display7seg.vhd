-- ============================================================================
-- Controlador de 4 displays de 7 segmentos (anodo comun, Amiba7)
--   Segmentos y anodos activos en BAJO (anodos con transistor PNP).
--   seg(0)=a ... seg(6)=g
--   Cada digito recibe un codigo de 5 bits:
--     0..15  -> 0-F hexadecimal
--     16     -> "P"     17 -> "t"     18 -> "H"    19 -> "-"
--     otros  -> apagado
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity display7seg is
    port (
        clk   : in  std_logic;
        d1    : in  std_logic_vector(4 downto 0);  -- digito izquierdo
        d2    : in  std_logic_vector(4 downto 0);
        d3    : in  std_logic_vector(4 downto 0);
        d4    : in  std_logic_vector(4 downto 0);  -- digito derecho
        dp    : in  std_logic_vector(3 downto 0);  -- puntos (d1..d4 -> bit3..bit0)
        seg   : out std_logic_vector(6 downto 0);
        dot   : out std_logic;
        anode : out std_logic_vector(3 downto 0)   -- anode(0)=DP1 ... anode(3)=DP4
    );
end entity;

architecture rtl of display7seg is
    signal refresh : unsigned(17 downto 0) := (others => '0');
    signal sel     : std_logic_vector(1 downto 0);
    signal code    : std_logic_vector(4 downto 0);
    signal segs    : std_logic_vector(6 downto 0);  -- activos en alto: g f e d c b a
begin
    process (clk)
    begin
        if rising_edge(clk) then
            refresh <= refresh + 1;      -- 50 MHz / 2^16 ~ 763 Hz por digito
        end if;
    end process;
    sel <= std_logic_vector(refresh(17 downto 16));

    process (sel, d1, d2, d3, d4, dp)
    begin
        case sel is
            when "00"   => code <= d1; anode <= "1110"; dot <= not dp(3);
            when "01"   => code <= d2; anode <= "1101"; dot <= not dp(2);
            when "10"   => code <= d3; anode <= "1011"; dot <= not dp(1);
            when others => code <= d4; anode <= "0111"; dot <= not dp(0);
        end case;
    end process;

    process (code)
    begin
        case to_integer(unsigned(code)) is      --  gfedcba
            when 0  => segs <= "0111111";
            when 1  => segs <= "0000110";
            when 2  => segs <= "1011011";
            when 3  => segs <= "1001111";
            when 4  => segs <= "1100110";
            when 5  => segs <= "1101101";
            when 6  => segs <= "1111101";
            when 7  => segs <= "0000111";
            when 8  => segs <= "1111111";
            when 9  => segs <= "1101111";
            when 10 => segs <= "1110111";  -- A
            when 11 => segs <= "1111100";  -- b
            when 12 => segs <= "0111001";  -- C
            when 13 => segs <= "1011110";  -- d
            when 14 => segs <= "1111001";  -- E
            when 15 => segs <= "1110001";  -- F
            when 16 => segs <= "1110011";  -- P
            when 17 => segs <= "1111000";  -- t
            when 18 => segs <= "1110110";  -- H
            when 19 => segs <= "1000000";  -- -
            when others => segs <= "0000000";
        end case;
    end process;

    seg <= not segs;   -- activo en bajo
end architecture;
