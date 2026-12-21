-- ============================================================================
-- 4 displays de 7 segmentos SIN multiplexar (Cyclone V GX Starter Kit)
--   Cada digito tiene sus 7 pines. Segmentos activos en BAJO.
--   hexN(0)=a ... hexN(6)=g.   d1 (izquierda) -> HEX3 ... d4 (derecha) -> HEX0
--   Codigos: 0..15 hex, 16 P, 17 t, 18 H, 19 -, otros apagado
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity hex4_direct is
    port (
        d1   : in  std_logic_vector(4 downto 0);
        d2   : in  std_logic_vector(4 downto 0);
        d3   : in  std_logic_vector(4 downto 0);
        d4   : in  std_logic_vector(4 downto 0);
        hex3 : out std_logic_vector(6 downto 0);
        hex2 : out std_logic_vector(6 downto 0);
        hex1 : out std_logic_vector(6 downto 0);
        hex0 : out std_logic_vector(6 downto 0)
    );
end entity;

architecture rtl of hex4_direct is
    function seg7 (code : std_logic_vector(4 downto 0)) return std_logic_vector is
        variable s : std_logic_vector(6 downto 0);          -- gfedcba, activo en alto
    begin
        case to_integer(unsigned(code)) is
            when 0  => s := "0111111";  when 1  => s := "0000110";
            when 2  => s := "1011011";  when 3  => s := "1001111";
            when 4  => s := "1100110";  when 5  => s := "1101101";
            when 6  => s := "1111101";  when 7  => s := "0000111";
            when 8  => s := "1111111";  when 9  => s := "1101111";
            when 10 => s := "1110111";  when 11 => s := "1111100";
            when 12 => s := "0111001";  when 13 => s := "1011110";
            when 14 => s := "1111001";  when 15 => s := "1110001";
            when 16 => s := "1110011";  when 17 => s := "1111000";
            when 18 => s := "1110110";  when 19 => s := "1000000";
            when others => s := "0000000";
        end case;
        return not s;                                       -- activo en bajo
    end function;
begin
    hex3 <= seg7(d1);
    hex2 <= seg7(d2);
    hex1 <= seg7(d3);
    hex0 <= seg7(d4);
end architecture;
