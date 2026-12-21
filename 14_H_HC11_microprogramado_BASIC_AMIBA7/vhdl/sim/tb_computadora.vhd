-- ==========================================================================
--  tb_computadora.vhd
--  Banco de pruebas de la computadora con el programa monitor.asm (el que
--  esté en programa_pkg.vhd).  Simula a PuTTY: recibe lo que transmite la
--  SCI y le envía comandos por RXD.   ce = '1' (velocidad máxima).
--
--  Para acortar la simulación se usa CLK_HZ = 1 MHz con reloj real de 50 MHz:
--  el LCD y la SCI van 50 veces más rápido (9600 baud -> 480 000 baud).
--  Comprueba: mensaje de bienvenida, M 0200 / A5, D 0200 muestra "0200: A5",
--  los LEDs muestran el último carácter recibido y la línea 1 del LCD.
--  Despues entra a BASIC (B), calcula ? 2+3*4 (14) y corre un programa de
--  dos lineas (25). Termina con "tb_computadora OK" o con el numero de errores.
--  ModelSim:  cd <carpeta sim>   y   do sim_computadora.do   (run -all)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_computadora is
end entity;

architecture sim of tb_computadora is
  constant T     : time := 20 ns;
  constant TBIT  : time := (1000000 / 9600) * T;    -- bit de la SCI con CLK_HZ = 1 MHz

  signal clk    : std_logic := '0';
  signal rst    : std_logic := '1';
  signal sw     : std_logic_vector(7 downto 0) := x"00";
  signal leds, dispb, disph : std_logic_vector(7 downto 0);
  signal pc     : std_logic_vector(15 downto 0);
  signal a, b, ccr : std_logic_vector(7 downto 0);
  signal up     : std_logic_vector(11 downto 0);
  signal fin    : std_logic;
  signal lcd_rs, lcd_rw, lcd_e : std_logic;
  signal lcd_d  : std_logic_vector(7 downto 0);
  signal rxd    : std_logic := '1';
  signal txd    : std_logic;
  signal fin_sim : boolean := false;

  -- "pantalla de PuTTY"
  signal salida : string(1 to 4096) := (others => ' ');
  signal nsal   : integer := 0;

  type t_linea is array (0 to 15) of character;
  signal linea1 : t_linea := (others => ' ');

  function contiene(buf : string; n : integer; pat : string) return boolean is
  begin
    for i in 1 to n - pat'length + 1 loop
      if buf(i to i + pat'length - 1) = pat then
        return true;
      end if;
    end loop;
    return false;
  end function;
begin
  clk <= not clk after T/2 when not fin_sim;

  dut : entity work.computadora
    generic map (CLK_HZ => 1000000, BAUD => 9600)
    port map (clk => clk, ce => '1', rst => rst, irq_n => '1', xirq_n => '1',
              switches => sw, leds => leds, dispb => dispb, disph => disph,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d,
              rxd => rxd, txd => txd,
              pc_o => pc, a_o => a, b_o => b, ccr_o => ccr, up_o => up, fin_instr => fin);

  -- receptor de la "PC": decodifica lo que transmite la SCI (8N1)
  terminal : process
    variable c : std_logic_vector(7 downto 0);
  begin
    wait until falling_edge(txd);
    wait for TBIT / 2;
    if txd = '0' then
      for i in 0 to 7 loop
        wait for TBIT;
        c(i) := txd;
      end loop;
      wait for TBIT;                                   -- bit de paro
      if nsal < salida'length then
        salida(nsal + 1) <= character'val(to_integer(unsigned(c)));
        nsal <= nsal + 1;
      end if;
    end if;
  end process;

  -- modelo del LCD (línea 1)
  modelo_lcd : process (lcd_e)
    variable cursor : integer range 0 to 127 := 0;
  begin
    if falling_edge(lcd_e) then
      if lcd_rs = '0' then
        if lcd_d = x"01" then
          linea1 <= (others => ' ');
          cursor := 0;
        elsif lcd_d(7) = '1' then
          cursor := to_integer(unsigned(lcd_d(6 downto 0)));
        end if;
      else
        if cursor < 16 then
          linea1(cursor) <= character'val(to_integer(unsigned(lcd_d)));
        end if;
        cursor := (cursor + 1) mod 128;
      end if;
    end if;
  end process;

  estimulo : process
    procedure envia(s : string) is                     -- teclea en "PuTTY"
      variable v : std_logic_vector(7 downto 0);
    begin
      for k in s'range loop
        v := std_logic_vector(to_unsigned(character'pos(s(k)), 8));
        rxd <= '0';  wait for TBIT;                    -- inicio
        for i in 0 to 7 loop
          rxd <= v(i);  wait for TBIT;
        end loop;
        rxd <= '1';  wait for 2*TBIT;                  -- paro (+ pausa)
      end loop;
    end procedure;
    constant CR : string := (1 => character'val(13));
    variable txt : string(1 to 16);
    variable errores : integer := 0;
    procedure revisar(c : boolean; m : string) is
    begin
      if not c then
        report "ERROR: " & m severity error;
        errores := errores + 1;
      end if;
    end procedure;
    -- espera a que la "pantalla de PuTTY" contenga pat (maximo tmax)
    procedure espera(pat : string; tmax : time) is
      variable t0 : time;
    begin
      t0 := now;
      while not contiene(salida, nsal, pat) and now - t0 < tmax loop
        wait for 20 us;
      end loop;
      revisar(contiene(salida, nsal, pat), "no aparecio: " & pat);
      if contiene(salida, nsal, pat) then
        report "PuTTY recibio: " & pat;
      end if;
    end procedure;
  begin
    rst <= '1';
    wait for 10*T;
    rst <= '0';

    wait for 4 ms;                                     -- bienvenida + inicio del LCD
    revisar(contiene(salida, nsal, "Monitor HC11"), "no llego el mensaje de bienvenida");
    report "Bienvenida del monitor recibida";

    envia("M 0200" & CR);
    envia("A5" & CR);
    envia("." & CR);
    envia("D 0200" & CR);
    wait for 4 ms;

    revisar(contiene(salida, nsal, "0200: A5 "), "el volcado D 0200 no muestra A5");
    revisar(leds = x"0D", "los LEDs deberian mostrar $0D (Enter)");
    for i in 0 to 15 loop
      txt(i+1) := linea1(i);
    end loop;
    revisar(txt = "MONITOR HC11 SCI", "LCD linea 1 = " & txt);
    report "Monitor: M/D, LEDs y LCD revisados";

    -- BASIC
    envia("B" & CR);
    espera("HC11 BASIC", 30 ms);
    espera("OK", 10 ms);
    envia("? 2+3*4" & CR);
    espera(" 14 ", 30 ms);
    envia("10 A=5" & CR);
    envia("20 ? A*A" & CR);
    envia("RUN" & CR);
    espera(" 25 ", 30 ms);
    wait for 1 ms;

    report "FIN DE LA SIMULACION. Salida de la SCI:" & LF & salida(1 to nsal) severity note;
    if errores = 0 then
      report "tb_computadora OK: monitor, M/D, LEDs, LCD y BASIC (14 y 25)";
    else
      report "tb_computadora: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin_sim <= true;
    wait;
  end process;
end architecture;
