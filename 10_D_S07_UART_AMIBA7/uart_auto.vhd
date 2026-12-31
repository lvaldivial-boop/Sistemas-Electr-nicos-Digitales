-- uart_auto.vhd : envia la letra 'A' (0x41) cada 0.5 s sin necesidad de botones.
-- KEY[0] = reset (activo en bajo).
library ieee;
use ieee.std_logic_1164.all;

entity uart_auto is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(1 downto 0);
    SW       : in  std_logic_vector(7 downto 0);
    UART_TX  : out std_logic;
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity;

architecture rtl of uart_auto is
  constant HALF_SEC : integer := 25000000;      -- 0.5 s a 50 MHz
  signal timer   : integer range 0 to HALF_SEC-1 := 0;
  signal start_p : std_logic := '0';
  signal busy_s  : std_logic;
begin
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      if timer = HALF_SEC-1 then
        timer   <= 0;
        start_p <= '1';
      else
        timer   <= timer + 1;
        start_p <= '0';
      end if;
    end if;
  end process;

  u_tx : entity work.uart_tx
    generic map (CLKS_PER_BIT => 434)
    port map (clk => CLOCK_50, rst_n => KEY(0), start => start_p,
              data => x"41", tx => UART_TX, busy => busy_s);

  LEDR    <= SW;
  LEDG(0) <= busy_s;
end architecture;
