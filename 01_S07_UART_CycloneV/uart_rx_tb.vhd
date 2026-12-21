-- uart_rx_tb.vhd : banco de pruebas del receptor UART 8N1 (sesion 7).
-- Genera en la linea rx las tramas de 55h y A3h, y un pulso de ruido mas
-- corto que medio bit, y revisa que el receptor entregue los dos bytes con un
-- pulso en valid y que ignore el ruido.
library ieee;
use ieee.std_logic_1164.all;

entity uart_rx_tb is
end entity;

architecture sim of uart_rx_tb is
  constant CLKS  : integer := 434;
  constant T     : time    := 20 ns;
  constant BIT_T : time    := CLKS * T;
  signal clk    : std_logic := '0';
  signal rst_n  : std_logic := '0';
  signal rx     : std_logic := '1';           -- en reposo la linea esta en 1
  signal data   : std_logic_vector(7 downto 0);
  signal valid  : std_logic;
  signal ultimo : std_logic_vector(7 downto 0) := (others => '0');
  signal cuenta : integer := 0;               -- bytes entregados por el receptor
  signal fin    : boolean := false;
begin
  clk <= not clk after T / 2 when not fin else '0';

  dut : entity work.uart_rx
    generic map (CLKS_PER_BIT => CLKS)
    port map (clk => clk, rst_n => rst_n, rx => rx, data => data, valid => valid);

  -- registra lo que entrega el receptor
  process(clk)
  begin
    if rising_edge(clk) then
      if valid = '1' then
        ultimo <= data;
        cuenta <= cuenta + 1;
      end if;
    end if;
  end process;

  process
    variable errores  : integer := 0;
    variable esperado : integer := 0;

    procedure mandar(b : std_logic_vector(7 downto 0)) is
    begin
      rx <= '0';                              -- bit de inicio
      wait for BIT_T;
      for i in 0 to 7 loop                    -- datos, LSB primero
        rx <= b(i);
        wait for BIT_T;
      end loop;
      rx <= '1';                              -- bit de parada
      wait for BIT_T;
      wait for BIT_T;                         -- reposo entre tramas
      esperado := esperado + 1;
      if cuenta /= esperado then
        report "el receptor no entrego el byte (valid no llego)" severity error;
        errores := errores + 1;
      elsif ultimo /= b then
        report "el receptor entrego un byte distinto" severity error;
        errores := errores + 1;
      end if;
    end procedure;

  begin
    rst_n <= '0';
    wait for 200 ns;
    rst_n <= '1';
    wait for 2 us;
    mandar(x"55");
    mandar(x"A3");
    rx <= '0';                                -- ruido: 2 us, menos de medio bit
    wait for 2 us;
    rx <= '1';
    wait for 3 * BIT_T;
    if cuenta /= esperado then
      report "el receptor tomo el ruido como un byte" severity error;
      errores := errores + 1;
    end if;
    if errores = 0 then
      report "uart_rx_tb: TODO CORRECTO" severity note;
    else
      report "uart_rx_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
