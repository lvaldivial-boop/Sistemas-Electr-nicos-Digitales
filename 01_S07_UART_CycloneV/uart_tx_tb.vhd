-- uart_tx_tb.vhd : banco de pruebas del transmisor UART 8N1 (sesion 7).
-- Envia 55h y A3h, lee la linea tx a la mitad de cada bit y revisa el bit de
-- inicio, los 8 datos (LSB primero) y el bit de parada.
-- Al final imprime "uart_tx_tb: TODO CORRECTO" o el numero de errores.
library ieee;
use ieee.std_logic_1164.all;

entity uart_tx_tb is
end entity;

architecture sim of uart_tx_tb is
  constant CLKS  : integer := 434;            -- 50 MHz / 115200
  constant T     : time    := 20 ns;          -- periodo de 50 MHz
  constant BIT_T : time    := CLKS * T;       -- 8.68 us por bit
  signal clk   : std_logic := '0';
  signal rst_n : std_logic := '0';
  signal start : std_logic := '0';
  signal data  : std_logic_vector(7 downto 0) := (others => '0');
  signal tx    : std_logic;
  signal busy  : std_logic;
  signal fin   : boolean := false;
begin
  clk <= not clk after T / 2 when not fin else '0';

  dut : entity work.uart_tx
    generic map (CLKS_PER_BIT => CLKS)
    port map (clk => clk, rst_n => rst_n, start => start, data => data, tx => tx, busy => busy);

  process
    variable errores : integer := 0;

    procedure enviar(b : std_logic_vector(7 downto 0)) is
      variable r : std_logic_vector(7 downto 0);
    begin
      wait until rising_edge(clk);
      data  <= b;
      start <= '1';                           -- pulso de un ciclo
      wait until rising_edge(clk);
      start <= '0';
      wait until tx = '0';                    -- empieza el bit de inicio
      wait for BIT_T / 2;                     -- mitad del bit de inicio
      if tx /= '0' then
        report "bit de inicio incorrecto" severity error;
        errores := errores + 1;
      end if;
      for i in 0 to 7 loop                    -- mitad de cada bit de datos
        wait for BIT_T;
        r(i) := tx;
      end loop;
      wait for BIT_T;                         -- mitad del bit de parada
      if tx /= '1' then
        report "bit de parada incorrecto" severity error;
        errores := errores + 1;
      end if;
      if r /= b then
        report "dato recibido distinto del enviado" severity error;
        errores := errores + 1;
      end if;
      if busy = '1' then
        wait until busy = '0';                -- termina la trama
      end if;
    end procedure;

  begin
    rst_n <= '0';
    wait for 200 ns;
    rst_n <= '1';
    wait for 1 us;
    enviar(x"55");                            -- 0101 0101: bits alternados
    enviar(x"A3");                            -- 1010 0011
    wait for 5 us;
    if errores = 0 then
      report "uart_tx_tb: TODO CORRECTO" severity note;
    else
      report "uart_tx_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
