-- medidor_tb.vhd : testbench de medidor_frecuencia con el reloj real de 50 MHz.
--   Prueba 1: 400 Hz con 70 % en alto -> f_cent = 40000, duty_dec = 700
--   Prueba 2: periodo de 2079 us con 1386 us en alto (astable con RV1 = 0)
--             -> f_cent = 48100, duty_dec = 666
--   Prueba 3: la senal se detiene -> sin_senal = 1 (TIMEOUT_MS reducido a 20 ms)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity medidor_tb is
end entity;

architecture sim of medidor_tb is
  signal clk       : std_logic := '0';
  signal rst       : std_logic := '1';
  signal sig       : std_logic := '0';
  signal sig_s     : std_logic;
  signal f_cent    : unsigned(19 downto 0);
  signal duty_dec  : unsigned(9 downto 0);
  signal sin_senal : std_logic;
  signal nuevo     : std_logic;
  signal fin       : boolean := false;
begin
  clk <= not clk after 10 ns when not fin else '0';

  dut : entity work.medidor_frecuencia
    generic map (CLK_HZ => 50_000_000, TIMEOUT_MS => 20)
    port map (clk => clk, rst => rst, sig => sig, sig_s => sig_s, f_cent => f_cent,
              duty_dec => duty_dec, sin_senal => sin_senal, nuevo => nuevo);

  process
    variable errores : natural := 0;
    procedure periodos(t_alto, t_bajo : time; n : natural) is
    begin
      for k in 1 to n loop
        sig <= '1'; wait for t_alto;
        sig <= '0'; wait for t_bajo;
      end loop;
    end procedure;
    procedure revisa(ok : boolean; msg : string) is
    begin
      if not ok then
        report msg severity error;
        errores := errores + 1;
      end if;
    end procedure;
  begin
    wait for 100 ns;
    rst <= '0';
    -- 1) 400 Hz, 70 %
    periodos(1750 us, 750 us, 3);
    sig <= '1'; wait for 10 us;              -- cierra el tercer periodo
    report "400 Hz: f_cent = " & integer'image(to_integer(f_cent)) &
           " duty_dec = " & integer'image(to_integer(duty_dec));
    revisa(f_cent = 40000, "frecuencia incorrecta (400 Hz)");
    revisa(duty_dec = 700, "ciclo de trabajo incorrecto (70 %)");
    revisa(sin_senal = '0', "sin_senal deberia ser 0");
    sig <= '0'; wait for 740 us;
    -- 2) astable con RV1 = 0: 2079 us de periodo, 1386 us en alto
    periodos(1386 us, 693 us, 3);
    sig <= '1'; wait for 10 us;
    report "481 Hz: f_cent = " & integer'image(to_integer(f_cent)) &
           " duty_dec = " & integer'image(to_integer(duty_dec));
    revisa(f_cent = 48100, "frecuencia incorrecta (481 Hz)");
    revisa(duty_dec = 666, "ciclo de trabajo incorrecto (66.6 %)");
    -- 3) la senal se queda en alto (como con HLT, pero en 1)
    wait for 25 ms;
    revisa(sin_senal = '1', "no detecto la falta de senal");
    report "sin senal: sin_senal = " & std_logic'image(sin_senal);
    wait for 1 ns;
    if errores = 0 then
      report "medidor_tb OK: 400.00 Hz 70.0 %, 481.00 Hz 66.6 % y SIN SENAL";
    else
      report "medidor_tb: " & integer'image(errores) & " error(es)" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
