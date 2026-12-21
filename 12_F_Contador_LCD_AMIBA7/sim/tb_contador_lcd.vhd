-- tb_contador_lcd.vhd : banco de pruebas del contador con LCD (apendice F), para ModelSim o Vivado.
-- Divisor acelerado: LIMIT = 1 999 999 y PULSE_BIT = 20 -> un "segundo" = 40 ms.
-- Un modelo del LCD arma cada byte en el flanco de bajada de E (modo de 4 bits) y guarda
-- los caracteres. Cada vez que termina de escribirse la linea 2 la revisa: el decimal y el
-- binario deben ser el mismo numero. Revisa tambien la linea 1, RW = 0 y D0..D3 = 0.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_contador_lcd is
end entity;

architecture sim of tb_contador_lcd is
  constant T : time := 20 ns;
  signal clk : std_logic := '0';
  signal pb1 : std_logic := '1';
  signal pb2 : std_logic := '0';
  signal led : std_logic_vector(7 downto 0);
  signal lcd_rs, lcd_rw, lcd_e : std_logic;
  signal lcd_d : std_logic_vector(7 downto 0);
  signal fin : boolean := false;
  -- visibles en la forma de onda
  signal linea1, linea2 : string(1 to 16) := (others => ' ');
  signal cuenta_lcd : integer := -1;
  signal byte_lcd : std_logic_vector(7 downto 0) := x"00";
begin
  clk <= not clk after T / 2 when not fin else '0';

  dut : entity work.amiba7_contador_lcd_top
    generic map (LIMIT => 1_999_999, PULSE_BIT => 20, RIPPLE => false)
    port map (CLK50 => clk, PB1 => pb1, PB2 => pb2, LED => led,
              LCD_RS => lcd_rs, LCD_RW => lcd_rw, LCD_E => lcd_e, LCD_D => lcd_d);

  modelo : process
    type ddram_t is array (0 to 127) of character;
    variable ram : ddram_t := (others => ' ');
    variable dir, nib, v, bin : integer := 0;
    variable alto : std_logic_vector(3 downto 0);
    variable b : std_logic_vector(7 downto 0);
    variable l2 : string(1 to 16);
    variable vistas, errores : integer := 0;
    variable ultima : integer := -1;
    procedure revisar(c : boolean; m : string) is
    begin
      if not c then report "ERROR: " & m severity error; errores := errores + 1; end if;
    end procedure;
    function dig(c : character) return integer is
    begin
      return character'pos(c) - 48;
    end function;
  begin
    loop
      wait until falling_edge(lcd_e) or fin;
      exit when fin;
      revisar(lcd_rw = '0', "RW debe estar en 0");
      revisar(lcd_d(3 downto 0) = "0000", "D0..D3 deben estar en 0");
      if nib < 4 then
        nib := nib + 1;                        -- inicializacion: nibbles solos
      elsif (nib mod 2) = 0 then
        alto := lcd_d(7 downto 4); nib := nib + 1;
      else
        b := alto & lcd_d(7 downto 4); nib := nib + 1; byte_lcd <= b;
        if lcd_rs = '0' then
          if b(7) = '1' then dir := to_integer(unsigned(b(6 downto 0))); end if;
        else
          ram(dir) := character'val(to_integer(unsigned(b)));
          dir := (dir + 1) mod 128;
          if dir = 16#50# then                 -- se acaba de escribir la linea 2 completa
            for k in 0 to 15 loop
              l2(k + 1) := ram(16#40# + k);
            end loop;
            linea2 <= l2;
            for k in 0 to 15 loop linea1(k + 1) <= ram(k); end loop;
            v := 100 * dig(l2(5)) + 10 * dig(l2(6)) + dig(l2(7));
            bin := 0;
            for k in 10 to 16 loop
              bin := 2 * bin; if l2(k) = '1' then bin := bin + 1; end if;
            end loop;
            revisar(l2(1 to 4) = "Cnt=" and l2(9) = 'b', "formato de la linea 2: " & l2);
            revisar(v = bin, "decimal y binario no coinciden: " & l2);
            if v /= ultima then
              report "LCD linea 2: [" & l2 & "]";
              ultima := v; vistas := vistas + 1; cuenta_lcd <= v;
            end if;
          end if;
        end if;
      end if;
    end loop;
    revisar(linea1 = "Segundero AMIBA7", "linea 1: [" & linea1 & "]");
    revisar(vistas >= 3, "se vieron menos de 3 cuentas distintas en el LCD");
    report "Linea 1: [" & linea1 & "]";
    if errores = 0 then
      report "tb_contador_lcd OK: linea 1, " & integer'image(vistas) & " cuentas en decimal y binario, RW = 0" severity note;
    else
      report "tb_contador_lcd: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    wait;
  end process;

  estimulo : process
  begin
    pb1 <= '1'; wait for 1 us; pb1 <= '0';    -- PB1: reset del conteo
    wait for 190 ms;
    fin <= true;
    wait;
  end process;
end architecture;
