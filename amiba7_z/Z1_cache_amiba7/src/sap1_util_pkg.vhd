-- ============================================================================
-- Paquete de utilerias: conversiones a ASCII, mnemonicos SAP-1, BCD
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package sap1_util_pkg is
    subtype byte_t is std_logic_vector(7 downto 0);
    type lcd_line_t is array (0 to 15) of byte_t;

    function ch (c : character) return byte_t;
    function hex_ascii (n : std_logic_vector(3 downto 0)) return byte_t;
    function is_hex (c : byte_t) return boolean;
    function hex_val (c : byte_t) return std_logic_vector;
    function to_upper (c : byte_t) return byte_t;
    -- mnemonico del opcode, i = 0..2
    function mnem_char (op : std_logic_vector(3 downto 0); i : natural) return byte_t;
    -- '1' si el opcode lleva operando (LDA/ADD/SUB)
    function has_operand (op : std_logic_vector(3 downto 0)) return boolean;
    -- binario 8 bits -> 3 digitos BCD (centenas & decenas & unidades)
    function to_bcd (v : byte_t) return std_logic_vector;
    -- 16 caracteres -> vector de 128 bits (caracter 0 en los bits 127..120)
    function pack_line (l : lcd_line_t) return std_logic_vector;
    function bool_sl (b : boolean) return std_logic;
end package;

package body sap1_util_pkg is

    function ch (c : character) return byte_t is
    begin
        return std_logic_vector(to_unsigned(character'pos(c), 8));
    end function;

    function hex_ascii (n : std_logic_vector(3 downto 0)) return byte_t is
        variable u : natural := to_integer(unsigned(n));
    begin
        if u < 10 then
            return std_logic_vector(to_unsigned(48 + u, 8));      -- '0'..'9'
        else
            return std_logic_vector(to_unsigned(55 + u, 8));      -- 'A'..'F'
        end if;
    end function;

    function is_hex (c : byte_t) return boolean is
        variable u : natural := to_integer(unsigned(c));
    begin
        return (u >= 48 and u <= 57) or (u >= 65 and u <= 70);
    end function;

    function hex_val (c : byte_t) return std_logic_vector is
        variable u : natural := to_integer(unsigned(c));
    begin
        if u >= 65 then
            return std_logic_vector(to_unsigned((u - 55) mod 16, 4));
        else
            return std_logic_vector(to_unsigned((u - 48) mod 16, 4));
        end if;
    end function;

    function to_upper (c : byte_t) return byte_t is
        variable r : byte_t;
    begin
        r := c;
        if unsigned(c) >= 97 and unsigned(c) <= 122 then
            r := std_logic_vector(unsigned(c) - 32);
        end if;
        return r;
    end function;

    function mnem_char (op : std_logic_vector(3 downto 0); i : natural) return byte_t is
        type m_t is array (0 to 2) of character;
        variable m : m_t;
    begin
        case op is
            when "0000" => m := ('L', 'D', 'A');
            when "0001" => m := ('A', 'D', 'D');
            when "0010" => m := ('S', 'U', 'B');
            when "1110" => m := ('O', 'U', 'T');
            when "1111" => m := ('H', 'L', 'T');
            when others => m := ('?', '?', '?');
        end case;
        return ch(m(i mod 3));
    end function;

    function has_operand (op : std_logic_vector(3 downto 0)) return boolean is
    begin
        return op = "0000" or op = "0001" or op = "0010";
    end function;

    function to_bcd (v : byte_t) return std_logic_vector is
        variable n : natural := to_integer(unsigned(v));
        variable r : std_logic_vector(11 downto 0);
    begin
        r(11 downto 8) := std_logic_vector(to_unsigned(n / 100, 4));
        r(7 downto 4)  := std_logic_vector(to_unsigned((n / 10) mod 10, 4));
        r(3 downto 0)  := std_logic_vector(to_unsigned(n mod 10, 4));
        return r;
    end function;

    function pack_line (l : lcd_line_t) return std_logic_vector is
        variable r : std_logic_vector(127 downto 0);
    begin
        for i in 0 to 15 loop
            r(127 - 8 * i downto 120 - 8 * i) := l(i);
        end loop;
        return r;
    end function;

    function bool_sl (b : boolean) return std_logic is
    begin
        if b then return '1'; end if;
        return '0';
    end function;

end package body;
