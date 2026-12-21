-- uart_tx.vhd : transmisor UART 8N1
-- Reloj 50 MHz, 115200 baudios -> 434 ciclos por bit
library ieee;
use ieee.std_logic_1164.all;
 
entity uart_tx is
  generic (CLKS_PER_BIT : integer := 434);
  port (
    clk   : in  std_logic;
    rst_n : in  std_logic;
    start : in  std_logic;                      -- pulso de 1 ciclo
    data  : in  std_logic_vector(7 downto 0);
    tx    : out std_logic;
    busy  : out std_logic
  );
end entity;
 
architecture rtl of uart_tx is
  type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
  signal state : state_t := IDLE;
  signal cnt   : integer range 0 to CLKS_PER_BIT-1 := 0;
  signal idx   : integer range 0 to 7 := 0;
  signal shreg : std_logic_vector(7 downto 0) := (others => '0');
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= IDLE; tx <= '1'; busy <= '0'; cnt <= 0; idx <= 0;
      else
        case state is
          when IDLE =>
            tx <= '1'; busy <= '0'; cnt <= 0; idx <= 0;
            if start = '1' then
              shreg <= data; busy <= '1'; state <= START_BIT;
            end if;
          when START_BIT =>
            tx <= '0';
            if cnt = CLKS_PER_BIT-1 then
              cnt <= 0; state <= DATA_BITS;
            else
              cnt <= cnt + 1;
            end if;
          when DATA_BITS =>
            tx <= shreg(idx);
            if cnt = CLKS_PER_BIT-1 then
              cnt <= 0;
              if idx = 7 then
                idx <= 0; state <= STOP_BIT;
              else
                idx <= idx + 1;
              end if;
            else
              cnt <= cnt + 1;
            end if;
          when STOP_BIT =>
            tx <= '1';
            if cnt = CLKS_PER_BIT-1 then
              cnt <= 0; state <= IDLE;
            else
              cnt <= cnt + 1;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;