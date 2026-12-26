-- sistema_cache.vhd  (Z.1)
-- Une el generador de trazas, la cache y la memoria lenta, y cuenta
-- aciertos, fallos y ciclos totales del recorrido.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sistema_cache is
  generic (LAT : positive := 8);
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    patron   : in  std_logic_vector(1 downto 0);
    aciertos : out unsigned(15 downto 0);
    fallos   : out unsigned(15 downto 0);
    ciclos   : out unsigned(15 downto 0);
    listo    : out std_logic;
    -- para el banco de pruebas
    dbg_ack  : out std_logic;
    dbg_addr : out std_logic_vector(9 downto 0);
    dbg_data : out std_logic_vector(7 downto 0)
  );
end entity sistema_cache;

architecture estructural of sistema_cache is
  signal req, ack, hit, miss, mreq, mack, fin : std_logic;
  signal addr  : std_logic_vector(9 downto 0);
  signal data  : std_logic_vector(7 downto 0);
  signal mline : std_logic_vector(7 downto 0);
  signal mdata : std_logic_vector(31 downto 0);
  signal n_hit, n_miss, n_cyc : unsigned(15 downto 0) := (others => '0');
begin
  u_gen : entity work.gen_trazas
    port map (clk => clk, rst => rst, patron => patron, cpu_req => req,
              cpu_addr => addr, cpu_ack => ack, listo => fin);
  u_cache : entity work.cache_dm
    port map (clk => clk, rst => rst, cpu_req => req, cpu_addr => addr,
              cpu_ack => ack, cpu_data => data, acierto => hit, fallo => miss,
              mem_req => mreq, mem_line => mline, mem_ack => mack, mem_data => mdata);
  u_mem : entity work.mem_lenta
    generic map (LAT => LAT)
    port map (clk => clk, rst => rst, mem_req => mreq, mem_line => mline,
              mem_ack => mack, mem_data => mdata);

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        n_hit <= (others => '0'); n_miss <= (others => '0'); n_cyc <= (others => '0');
      else
        if hit  = '1' then n_hit  <= n_hit + 1;  end if;
        if miss = '1' then n_miss <= n_miss + 1; end if;
        if req  = '1' then n_cyc  <= n_cyc + 1;  end if;
      end if;
    end if;
  end process;

  aciertos <= n_hit;  fallos <= n_miss;  ciclos <= n_cyc;  listo <= fin;
  dbg_ack  <= ack;    dbg_addr <= addr;  dbg_data <= data;
end architecture estructural;
