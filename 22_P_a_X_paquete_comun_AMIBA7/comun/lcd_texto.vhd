-- lcd_texto.vhd : funciones para armar las dos lineas de 16 caracteres del
-- LCD 16x2 (lcd_ctrl de la sesion 11). Cada caracter ocupa 8 bits; el primer
-- caracter de la linea va en los bits 127..120.
--   txt("A=")      texto fijo
--   hexs(v)        v en hexadecimal (un caracter por cada 4 bits)
--   bin(v)         v en binario (un caracter por bit)
--   bitc(b)        '0' o '1'
--   dec3(v)        byte sin signo en decimal, 3 digitos
--   ascii(v)       el caracter v, o '.' si no es imprimible
--   pad16(s)       completa con espacios (o recorta) a 16 caracteres
-- Ejemplo:  lcd1 <= pad16(txt("A=") & hexs(ra) & txt(" B=") & hexs(rb));
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package lcd_texto_pkg is
  subtype linea_t is std_logic_vector(127 downto 0);
  function txt(s : string) return std_logic_vector;
  function hexs(v : std_logic_vector) return std_logic_vector;
  function bin(v : std_logic_vector) return std_logic_vector;
  function bitc(b : std_logic) return std_logic_vector;
  function dec3(v : std_logic_vector(7 downto 0)) return std_logic_vector;
  function ascii(v : std_logic_vector(7 downto 0)) return std_logic_vector;
  function pad16(s : std_logic_vector) return std_logic_vector;
end package;

package body lcd_texto_pkg is
  function txt(s : string) return std_logic_vector is
    variable r : std_logic_vector(8 * s'length - 1 downto 0);
  begin
    for i in 0 to s'length - 1 loop
      r(8 * (s'length - i) - 1 downto 8 * (s'length - i - 1)) :=
        std_logic_vector(to_unsigned(character'pos(s(s'low + i)), 8));
    end loop;
    return r;
  end function;

  function hexs(v : std_logic_vector) return std_logic_vector is
    constant N : natural := v'length / 4;
    variable nv : std_logic_vector(v'length - 1 downto 0) := v;
    variable r  : std_logic_vector(8 * N - 1 downto 0);
    variable d  : unsigned(7 downto 0);
  begin
    for i in 0 to N - 1 loop                         -- i = 0: digito izquierdo
      d := resize(unsigned(nv(4 * (N - i) - 1 downto 4 * (N - i - 1))), 8);
      if d < 10 then d := d + 48; else d := d + 55; end if;
      r(8 * (N - i) - 1 downto 8 * (N - i - 1)) := std_logic_vector(d);
    end loop;
    return r;
  end function;

  function bitc(b : std_logic) return std_logic_vector is
  begin
    if b = '1' then return x"31"; else return x"30"; end if;
  end function;

  function bin(v : std_logic_vector) return std_logic_vector is
    constant N : natural := v'length;
    variable nv : std_logic_vector(N - 1 downto 0) := v;
    variable r  : std_logic_vector(8 * N - 1 downto 0);
  begin
    for i in 0 to N - 1 loop
      r(8 * (N - i) - 1 downto 8 * (N - i - 1)) := bitc(nv(N - 1 - i));
    end loop;
    return r;
  end function;

  -- binario a BCD por "sumar 3 y desplazar" (double dabble), sin divisiones
  function dec3(v : std_logic_vector(7 downto 0)) return std_logic_vector is
    variable bcd : unsigned(11 downto 0) := (others => '0');
    variable r   : std_logic_vector(23 downto 0);
  begin
    for i in 7 downto 0 loop
      for k in 0 to 2 loop
        if bcd(4 * k + 3 downto 4 * k) > 4 then
          bcd(4 * k + 3 downto 4 * k) := bcd(4 * k + 3 downto 4 * k) + 3;
        end if;
      end loop;
      bcd := bcd(10 downto 0) & v(i);
    end loop;
    for k in 0 to 2 loop
      r(8 * k + 7 downto 8 * k) := std_logic_vector(resize(bcd(4 * k + 3 downto 4 * k), 8) + 48);
    end loop;
    return r;
  end function;

  function ascii(v : std_logic_vector(7 downto 0)) return std_logic_vector is
  begin
    if unsigned(v) >= 32 and unsigned(v) <= 126 then return v;
    else return x"2E"; end if;
  end function;

  function pad16(s : std_logic_vector) return std_logic_vector is
    variable nv : std_logic_vector(s'length - 1 downto 0) := s;
    variable r  : std_logic_vector(127 downto 0);
    variable l  : natural;
  begin
    for i in 0 to 15 loop
      r(8 * i + 7 downto 8 * i) := x"20";
    end loop;
    l := s'length;
    if l > 128 then l := 128; end if;
    for i in 0 to l - 1 loop
      r(127 - i) := nv(s'length - 1 - i);
    end loop;
    return r;
  end function;
end package body;
