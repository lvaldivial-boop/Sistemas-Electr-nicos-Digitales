-- lcd_texto_pkg.vhd  (Apendice Z, AMIBA 7)
-- Funciones para armar las dos lineas de 16 caracteres de la LCD:
--   txt("...")        linea con un texto fijo, rellena con espacios
--   pon_dec(l, p, v, n)  escribe v en decimal con n digitos desde la posicion p
--   pon_hex(l, p, v, n)  escribe v en hexadecimal con n digitos desde p
--   pon_txt(l, p, "..")  escribe un texto desde la posicion p
-- Usa byte_t, lcd_line_t y pack_line de sap1_util_pkg (Apendice I).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

package lcd_texto_pkg is
  function txt(s : string) return lcd_line_t;
  function bcd5(v : unsigned(15 downto 0)) return unsigned;     -- 5 digitos BCD
  procedure pon_txt(l : inout lcd_line_t; p : natural; s : string);
  procedure pon_dec(l : inout lcd_line_t; p : natural; v : unsigned(15 downto 0); n : positive);
  procedure pon_hex(l : inout lcd_line_t; p : natural; v : unsigned(15 downto 0); n : positive);
end package lcd_texto_pkg;

package body lcd_texto_pkg is
  function txt(s : string) return lcd_line_t is
    variable l : lcd_line_t := (others => x"20");
  begin
    for k in 0 to 15 loop
      if k < s'length then
        l(k) := ch(s(s'low + k));
      end if;
    end loop;
    return l;
  end function;

  function bcd5(v : unsigned(15 downto 0)) return unsigned is
    variable r : unsigned(35 downto 0) := (others => '0');
  begin
    r(15 downto 0) := v;
    for k in 0 to 15 loop
      for d in 0 to 4 loop
        if r(16 + 4*d + 3 downto 16 + 4*d) > 4 then
          r(16 + 4*d + 3 downto 16 + 4*d) := r(16 + 4*d + 3 downto 16 + 4*d) + 3;
        end if;
      end loop;
      r := r(34 downto 0) & '0';
    end loop;
    return r(35 downto 16);
  end function;

  procedure pon_txt(l : inout lcd_line_t; p : natural; s : string) is
  begin
    for k in 0 to s'length - 1 loop
      if p + k <= 15 then
        l(p + k) := ch(s(s'low + k));
      end if;
    end loop;
  end procedure;

  procedure pon_dec(l : inout lcd_line_t; p : natural; v : unsigned(15 downto 0); n : positive) is
    variable b : unsigned(19 downto 0);
    variable dig : unsigned(3 downto 0);
  begin
    b := bcd5(v);
    for k in 0 to n - 1 loop                      -- k = 0 es el digito de la izquierda
      dig := b(4*(n-1-k) + 3 downto 4*(n-1-k));
      if p + k <= 15 then
        l(p + k) := std_logic_vector(to_unsigned(48, 8) + resize(dig, 8));
      end if;
    end loop;
  end procedure;

  procedure pon_hex(l : inout lcd_line_t; p : natural; v : unsigned(15 downto 0); n : positive) is
  begin
    for k in 0 to n - 1 loop
      if p + k <= 15 then
        l(p + k) := hex_ascii(std_logic_vector(v(4*(n-1-k) + 3 downto 4*(n-1-k))));
      end if;
    end loop;
  end procedure;
end package body lcd_texto_pkg;
