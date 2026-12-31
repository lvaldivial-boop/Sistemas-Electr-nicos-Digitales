-- uart_eco.vhd : top-level. Eco por UART + envio manual.
--  * Todo byte recibido por UART_RX se muestra en LEDR[7:0] y se retransmite.
--  * KEY[1] (flanco de bajada) envia ademas el byte de SW[7:0].
--  * KEY[0] es reset (activo en bajo). LEDG[0] = transmisor ocupado.
library ieee;
use ieee.std_logic_1164.all;

entity uart_eco is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(1 downto 0);
    SW       : in  std_logic_vector(7 downto 0);
    UART_RX  : in  std_logic;
    UART_TX  : out std_logic;
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity;

architecture rtl of uart_eco is
  signal sync     : std_logic_vector(1 downto 0) := "11";
  signal prev     : std_logic := '1';
  signal btn_p    : std_logic := '0';
  signal rx_data  : std_logic_vector(7 downto 0);
  signal rx_valid : std_logic;
  signal tx_start : std_logic;
  signal tx_data  : std_logic_vector(7 downto 0);
  signal busy_s   : std_logic;
  signal last_rx  : std_logic_vector(7 downto 0) := (others => '0');
begin
  -- flanco de bajada de KEY[1]
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      sync(0) <= KEY(1);
      sync(1) <= sync(0);
      prev    <= sync(1);
      btn_p   <= prev and (not sync(1));
      if rx_valid = '1' then
        last_rx <= rx_data;
      end if;
    end if;
  end process;

  u_rx : entity work.uart_rx
    generic map (CLKS_PER_BIT => 434)
    port map (clk => CLOCK_50, rst_n => KEY(0), rx => UART_RX,
              data => rx_data, valid => rx_valid);

  tx_start <= rx_valid or btn_p;
  tx_data  <= rx_data when rx_valid = '1' else SW;

  u_tx : entity work.uart_tx
    generic map (CLKS_PER_BIT => 434)
    port map (clk => CLOCK_50, rst_n => KEY(0), start => tx_start,
              data => tx_data, tx => UART_TX, busy => busy_s);

  LEDR    <= last_rx;
  LEDG(0) <= busy_s;
end architecture;
