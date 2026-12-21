-- byoc24_tb.vhd : banco de pruebas del BYOC-24 con Tiny BASIC (apéndice C), para ModelSim.
-- Usa el nucleo con una UART acelerada (40 ciclos por bit en lugar de 434) para no
-- simular segundos enteros. Una "PC" lee lo que imprime el BASIC y le teclea comandos:
--   print 2+3*4          -> debe responder 14
--   10 a=5 / 20 print a*a / run   -> debe responder 25
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity byoc24_tb is
end entity;

architecture sim of byoc24_tb is
  constant T     : time := 20 ns;
  constant CPB   : integer := 40;
  constant BIT_T : time := CPB * T;              -- 800 ns por bit
  signal clk     : std_logic := '0';
  signal reset_n : std_logic := '0';
  signal ser_in  : std_logic := '1';
  signal ser_out : std_logic;
  signal areg    : std_logic_vector(7 downto 0);
  signal fin     : boolean := false;
  -- visibles en la forma de onda
  signal caracter : std_logic_vector(7 downto 0) := x"00";
  signal ultima   : string(1 to 48) := (others => ' ');
  signal prompts  : integer := 0;
  signal vio_banner, vio_14, vio_25 : boolean := false;

  function contiene(l : string; n : integer; p : string) return boolean is
  begin
    if n < p'length then return false; end if;
    for k in 1 to n - p'length + 1 loop
      if l(k to k + p'length - 1) = p then return true; end if;
    end loop;
    return false;
  end function;
  function solo(l : string; n : integer; p : string) return boolean is
    variable a : integer := 1;
    variable b : integer := n;
  begin                                          -- la linea, sin espacios, es p
    while a <= n and l(a) = ' ' loop a := a + 1; end loop;
    while b >= a and l(b) = ' ' loop b := b - 1; end loop;
    return (b - a + 1) = p'length and l(a to b) = p;
  end function;
begin
  clk <= not clk after T / 2 when not fin else '0';

  cpu : entity work.byoc24_core
    generic map (CLKS_PER_BIT => CPB)
    port map (CLOCK => clk, RESET => reset_n, RUN => '1',
              SerIn => ser_in, SerOut => ser_out, AReg32 => areg,
              Clk0 => open, Clk1 => open, IOR => open, IOW => open, txbusy => open,
              ADRS => open, HReg => open, LReg => open, ioinp => open,
              IOOut => open, IOPort => open, PROMout => open);

  -- PC, lado receptor
  pc_rx : process
    variable linea : string(1 to 48);
    variable n : integer := 0;
    variable b : std_logic_vector(7 downto 0);
    variable np : integer := 0;
  begin
    wait until falling_edge(ser_out);
    wait for BIT_T + BIT_T / 2;
    for k in 0 to 7 loop
      b(k) := ser_out; wait for BIT_T;
    end loop;
    caracter <= b;
    if b = x"0D" or b = x"0A" then
      if n > 0 then
        report "BASIC: " & linea(1 to n);
        ultima <= (others => ' '); ultima(1 to n) <= linea(1 to n);
        if contiene(linea, n, "Tiny BASIC") then vio_banner <= true; end if;
        if solo(linea, n, "14") then vio_14 <= true; end if;
        if solo(linea, n, "25") then vio_25 <= true; end if;
      end if;
      n := 0;
    else
      if b = x"3E" then np := np + 1; prompts <= np; end if;     -- '>'
      if n < 48 and to_integer(unsigned(b)) >= 32 then
        n := n + 1; linea(n) := character'val(to_integer(unsigned(b)));
      end if;
    end if;
  end process;

  -- PC, lado transmisor
  pc_tx : process
    variable errores : integer := 0;
    procedure tecla(c : character) is
      variable b : std_logic_vector(7 downto 0);
    begin
      b := std_logic_vector(to_unsigned(character'pos(c), 8));
      ser_in <= '0'; wait for BIT_T;
      for k in 0 to 7 loop ser_in <= b(k); wait for BIT_T; end loop;
      ser_in <= '1'; wait for BIT_T;
      wait for 30 * BIT_T;                       -- deja pasar el eco
    end procedure;
    procedure linea_cmd(s : string) is
      variable p0 : integer;
    begin
      p0 := prompts;
      for k in s'range loop tecla(s(k)); end loop;
      tecla(character'val(13));
      wait until prompts > p0 for 100 ms;        -- espera el siguiente prompt
      if prompts = p0 then report "ERROR: el BASIC no regreso al prompt tras " & s severity error; end if;
      wait for 50 * BIT_T;
    end procedure;
  begin
    reset_n <= '0'; wait for 1 us; reset_n <= '1';
    wait until prompts > 0 for 100 ms;
    if prompts = 0 then report "ERROR: no aparecio el prompt" severity error; errores := errores + 1; end if;
    wait for 50 * BIT_T;
    linea_cmd("print 2+3*4");
    linea_cmd("10 a=5");
    linea_cmd("20 print a*a");
    linea_cmd("run");
    if not vio_banner then report "ERROR: no aparecio el banner" severity error; errores := errores + 1; end if;
    if not vio_14 then report "ERROR: print 2+3*4 no dio 14" severity error; errores := errores + 1; end if;
    if not vio_25 then report "ERROR: el programa no imprimio 25" severity error; errores := errores + 1; end if;
    if errores = 0 then
      report "byoc24_tb: TODO CORRECTO (banner, 2+3*4 = 14, programa a*a = 25)" severity note;
    else
      report "byoc24_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
