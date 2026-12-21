-- uart_rx.vhd : receptor UART 8N1
-- Reloj 50 MHz, 115200 baudios -> 434 ciclos por bit.
-- 'valid' es un pulso de 1 ciclo con el byte nuevo en 'data'.
library ieee;
use ieee.std_logic_1164.all;
 
entity uart_rx is
  generic (CLKS_PER_BIT : integer := 434);
  port (
    clk   : in  std_logic;
    rst_n : in  std_logic;
    rx    : in  std_logic;                       -- entrada asincrona
    data  : out std_logic_vector(7 downto 0);
    valid : out std_logic
  );
end entity;
 
architecture rtl of uart_rx is
  type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
  signal state : state_t := IDLE;
  signal cnt   : integer range 0 to CLKS_PER_BIT-1 := 0;
  signal idx   : integer range 0 to 7 := 0;
  signal shreg : std_logic_vector(7 downto 0) := (others => '0');
  signal rx_m  : std_logic := '1';               -- sincronizador de 2 FF
  signal rx_s  : std_logic := '1';
begin
  process(clk)
  begin
    if rising_edge(clk) then
      rx_m <= rx;
      rx_s <= rx_m;
      valid <= '0';                              -- pulso de un solo ciclo
 
      if rst_n = '0' then
        state <= IDLE; cnt <= 0; idx <= 0;
      else
        case state is
          when IDLE =>
            cnt <= 0; idx <= 0;
            if rx_s = '0' then                   -- posible bit de inicio
              state <= START_BIT;
            end if;
          when START_BIT =>                      -- esperar al centro del bit
            if cnt = (CLKS_PER_BIT-1)/2 then
              cnt <= 0;
              if rx_s = '0' then
                state <= DATA_BITS;              -- inicio valido
              else
                state <= IDLE;                   -- era ruido
              end if;
            else
              cnt <= cnt + 1;
            end if;
          when DATA_BITS =>                      -- muestrear al centro de cada bit
            if cnt = CLKS_PER_BIT-1 then
              cnt <= 0;
              shreg(idx) <= rx_s;
              if idx = 7 then
                idx <= 0; state <= STOP_BIT;
              else
                idx <= idx + 1;
              end if;
            else
              cnt <= cnt + 1;
            end if;
          when STOP_BIT =>                       -- centro del bit de parada
            if cnt = CLKS_PER_BIT-1 then
              cnt <= 0; state <= IDLE;
              if rx_s = '1' then                 -- parada correcta
                data  <= shreg;
                valid <= '1';
              end if;
            else
              cnt <= cnt + 1;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;