-- amiba7_lcd_tb.vhd : banco de pruebas de la sesion 11 en la AMIBA 7 (apendice D), con todo el nivel superior.
-- Un modelo sencillo del HD44780 captura cada nibble en el flanco de bajada de E,
-- arma los bytes en modo de 4 bits y escribe los caracteres en su memoria DDRAM.
-- El banco revisa la inicializacion (3, 3, 3, 2 y luego 28h, 0Ch, 01h, 06h), la espera
-- inicial de mas de 40 ms, el ancho de E (minimo 450 ns) y el texto de las dos lineas.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity amiba7_lcd_tb is
end entity;

architecture sim of amiba7_lcd_tb is
  constant T : time := 20 ns;
  constant TXT1 : string(1 to 16) := "Hola AMIBA 7    ";
  constant TXT2 : string(1 to 16) := "SW=0010100110   ";

  function a_vector(s : string) return std_logic_vector is
    variable v : std_logic_vector(127 downto 0);
  begin
    for k in 0 to 15 loop
      v(127 - 8*k downto 120 - 8*k) := std_logic_vector(to_unsigned(character'pos(s(k + 1)), 8));
    end loop;
    return v;
  end function;

  signal clk    : std_logic := '0';
  signal rst_n  : std_logic := '0';
  signal lcd_rs, lcd_e, lcd_rw : std_logic;
  signal lcd_d  : std_logic_vector(3 downto 0);
  signal lcd_d8 : std_logic_vector(7 downto 0);
  signal pb     : std_logic_vector(4 downto 0) := "00001";
  signal sw     : std_logic_vector(7 downto 0) := "10100110";
  signal led    : std_logic_vector(7 downto 0);
  signal fin    : boolean := false;
  -- visibles en la forma de onda
  signal byte_lcd : std_logic_vector(7 downto 0) := x"00";
  signal n_bytes  : integer := 0;
begin
  clk <= not clk after T / 2 when not fin else '0';

  pb(0) <= not rst_n;                         -- PB1 activo en alto = reset
  dut : entity work.amiba7_s11_top
    port map (CLK50 => clk, PB => pb, SW => sw, LED => led,
              LCD_RS => lcd_rs, LCD_RW => lcd_rw, LCD_E => lcd_e, LCD_D => lcd_d8);
  lcd_d <= lcd_d8(7 downto 4);                -- D7..D4 del puerto P5

  modelo : process
    type ddram_t is array (0 to 127) of character;
    variable ram : ddram_t := (others => ' ');
    variable dir : integer := 0;
    variable nib : integer := 0;               -- nibbles recibidos
    variable alto : std_logic_vector(3 downto 0);
    variable b : std_logic_vector(7 downto 0);
    variable cuenta : integer := 0;            -- bytes completos en modo de 4 bits
    variable errores : integer := 0;
    variable t_sube : time := 0 ns;
    variable ancho_min : time := 1 sec;
    variable l1, l2 : string(1 to 16);
    type esp_t is array (0 to 3) of std_logic_vector(7 downto 0);
    constant ESP : esp_t := (x"28", x"0C", x"01", x"06");
    procedure revisar(c : boolean; m : string) is
    begin
      if not c then report "ERROR: " & m severity error; errores := errores + 1; end if;
    end procedure;
  begin
    wait until rst_n = '1';
    loop
      wait until rising_edge(lcd_e);
      t_sube := now;
      wait until falling_edge(lcd_e);
      if now - t_sube < ancho_min then ancho_min := now - t_sube; end if;
      if nib = 0 then
        revisar(now > 40 ms, "no se esperaron 40 ms tras el encendido");
        report "Primer pulso de E a " & time'image(now);
      end if;
      if nib < 4 then                          -- inicializacion en modo de 8 bits: un nibble
        if nib < 3 then revisar(lcd_d = "0011", "se esperaba el nibble 3");
        else            revisar(lcd_d = "0010", "se esperaba el nibble 2"); end if;
        nib := nib + 1;
      elsif (nib mod 2) = 0 then
        alto := lcd_d; nib := nib + 1;
      else
        b := alto & lcd_d; nib := nib + 1;
        byte_lcd <= b; n_bytes <= cuenta + 1;
        if cuenta < 4 then
          revisar(lcd_rs = '0' and b = ESP(cuenta), "comando de inicializacion incorrecto");
        end if;
        if lcd_rs = '0' then
          if b(7) = '1' then dir := to_integer(unsigned(b(6 downto 0))); end if;
        else
          ram(dir) := character'val(to_integer(unsigned(b)));
          dir := (dir + 1) mod 128;
        end if;
        cuenta := cuenta + 1;
        exit when cuenta = 4 + 34;             -- inicializacion + un refresco completo
      end if;
    end loop;
    for k in 0 to 15 loop
      l1(k + 1) := ram(k); l2(k + 1) := ram(16#40# + k);
    end loop;
    report "Linea 1: [" & l1 & "]";
    report "Linea 2: [" & l2 & "]";
    report "Ancho minimo de E: " & time'image(ancho_min);
    revisar(l1 = TXT1, "texto de la linea 1");
    revisar(l2 = TXT2, "texto de la linea 2");
    revisar(ancho_min >= 450 ns, "pulso de E demasiado corto");
    revisar(lcd_rw = '0', "RW debe quedar en 0");
    revisar(lcd_d8(3 downto 0) = "0000", "D0..D3 deben quedar en 0");
    revisar(led(7 downto 1) = sw(7 downto 1), "LED2..LED8 deben copiar SW2..SW8");
    if errores = 0 then
      report "amiba7_lcd_tb: TODO CORRECTO" severity note;
    else
      report "amiba7_lcd_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;

  process
  begin
    rst_n <= '0'; wait for 200 ns; rst_n <= '1'; wait;
  end process;
end architecture;
