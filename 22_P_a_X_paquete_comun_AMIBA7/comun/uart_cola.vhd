-- uart_cola.vhd : transmisor UART con una cola (FIFO) de 32 bytes.
-- Quien escribe pone el byte en 'dato' y da un pulso de un ciclo en 'wr'
-- mientras 'llena' = 0. La cola entrega los bytes a uart_tx (sesion 7) uno por
-- uno, esperando a que termine cada envio.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_cola is
  generic (CLKS_PER_BIT : integer := 434);         -- 50 MHz / 115200
  port (clk   : in  std_logic;
        rst_n : in  std_logic;
        wr    : in  std_logic;
        dato  : in  std_logic_vector(7 downto 0);
        llena : out std_logic;
        vacia : out std_logic;
        tx    : out std_logic);
end entity;

architecture rtl of uart_cola is
  type cola_t is array (0 to 31) of std_logic_vector(7 downto 0);
  signal cola   : cola_t;
  signal pe, pl : unsigned(4 downto 0) := (others => '0');   -- punteros escritura/lectura
  signal n      : unsigned(5 downto 0) := (others => '0');   -- bytes en la cola
  signal start  : std_logic := '0';
  signal busy   : std_logic;
  signal espera : std_logic := '0';
  signal byte   : std_logic_vector(7 downto 0) := (others => '0');
  signal sacar  : std_logic;
  signal meter  : std_logic;
begin
  meter <= '1' when wr = '1' and n /= 32 else '0';
  sacar <= '1' when espera = '0' and busy = '0' and start = '0' and n /= 0 else '0';

  process(clk)
  begin
    if rising_edge(clk) then
      start <= '0';
      if rst_n = '0' then
        pe <= (others => '0'); pl <= (others => '0'); n <= (others => '0');
        espera <= '0';
      else
        if meter = '1' then
          cola(to_integer(pe)) <= dato;
          pe <= pe + 1;
        end if;
        if sacar = '1' then
          byte   <= cola(to_integer(pl));
          pl     <= pl + 1;
          start  <= '1';
          espera <= '1';                 -- busy sube un ciclo despues de start
        elsif espera = '1' and busy = '1' then
          espera <= '0';
        end if;
        if meter = '1' and sacar = '0' then
          n <= n + 1;
        elsif meter = '0' and sacar = '1' then
          n <= n - 1;
        end if;
      end if;
    end if;
  end process;

  u_tx : entity work.uart_tx
    generic map (CLKS_PER_BIT => CLKS_PER_BIT)
    port map (clk => clk, rst_n => rst_n, start => start, data => byte,
              tx => tx, busy => busy);

  llena <= '1' when n = 32 else '0';
  vacia <= '1' when n = 0 else '0';
end architecture;
