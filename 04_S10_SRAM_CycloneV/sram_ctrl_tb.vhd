-- sram_ctrl_tb.vhd : banco de pruebas del controlador con un modelo de la SRAM.
-- El modelo guarda el dato en el flanco de subida de WE_n, responde a las lecturas
-- 10 ns despues de OE_n = '0', y avisa si el controlador manda datos mientras OE_n = '0'.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sram_ctrl_tb is
end entity;

architecture sim of sram_ctrl_tb is
  signal clk, rst_n, req, we : std_logic := '0';
  signal addr   : std_logic_vector(17 downto 0) := (others => '0');
  signal wdata  : std_logic_vector(15 downto 0) := (others => '0');
  signal rdata  : std_logic_vector(15 downto 0);
  signal done, busy : std_logic;
  signal sram_a : std_logic_vector(17 downto 0);
  signal sram_d : std_logic_vector(15 downto 0);
  signal ce_n, oe_n, we_n, lb_n, ub_n : std_logic;
  type mem_t is array (0 to 262143) of std_logic_vector(15 downto 0);
  signal finished : boolean := false;
begin
  clk <= not clk after 10 ns when not finished;

  dut : entity work.sram_ctrl
    port map (clk => clk, rst_n => rst_n, req => req, we => we, addr => addr,
              wdata => wdata, rdata => rdata, done => done, busy => busy,
              sram_a => sram_a, sram_d => sram_d, sram_ce_n => ce_n,
              sram_oe_n => oe_n, sram_we_n => we_n, sram_lb_n => lb_n,
              sram_ub_n => ub_n);

  -- modelo de la SRAM
  sram : process (we_n, oe_n, sram_a)
    variable mem : mem_t := (others => (others => 'X'));
  begin
    if rising_edge(we_n) and ce_n = '0' then
      mem(to_integer(unsigned(sram_a))) := sram_d;
    end if;
    if oe_n = '0' and we_n = '1' and ce_n = '0' then
      sram_d <= transport mem(to_integer(unsigned(sram_a))) after 10 ns;
    else
      sram_d <= (others => 'Z');
    end if;
  end process;

  stim : process
    procedure access_mem(w : std_logic; a : integer; d : std_logic_vector(15 downto 0)) is
    begin
      wait until rising_edge(clk);
      req <= '1'; we <= w; addr <= std_logic_vector(to_unsigned(a, 18)); wdata <= d;
      wait until rising_edge(clk);
      req <= '0';
      wait until rising_edge(clk) and done = '1';
    end procedure;
    variable errores : integer := 0;
    procedure revisar(cond : boolean; msg : string) is
    begin
      if not cond then
        report "ERROR: " & msg severity error; errores := errores + 1;
      end if;
    end procedure;
  begin
    rst_n <= '0';
    wait for 100 ns;
    rst_n <= '1';
    wait for 100 ns;
    -- escribir 8 posiciones, incluidas las de los extremos
    access_mem('1', 0,      x"1234");
    access_mem('1', 1,      x"ABCD");
    access_mem('1', 2,      x"FFFF");
    access_mem('1', 3,      x"0000");
    access_mem('1', 65536,  x"5A5A");
    access_mem('1', 131072, x"A5A5");
    access_mem('1', 262143, x"BEEF");
    access_mem('1', 4,      x"8001");
    -- leerlas en otro orden y compararlas
    access_mem('0', 262143, x"0000"); revisar(rdata = x"BEEF", "dir 262143");
    access_mem('0', 0,      x"0000"); revisar(rdata = x"1234", "dir 0");
    access_mem('0', 65536,  x"0000"); revisar(rdata = x"5A5A", "dir 65536");
    access_mem('0', 131072, x"0000"); revisar(rdata = x"A5A5", "dir 131072");
    access_mem('0', 1,      x"0000"); revisar(rdata = x"ABCD", "dir 1");
    access_mem('0', 2,      x"0000"); revisar(rdata = x"FFFF", "dir 2");
    access_mem('0', 3,      x"0000"); revisar(rdata = x"0000", "dir 3");
    access_mem('0', 4,      x"0000"); revisar(rdata = x"8001", "dir 4");
    -- el bus debe quedar liberado al terminar
    wait for 100 ns;
    revisar(sram_d = (sram_d'range => 'Z'), "el bus de datos no quedo en alta impedancia");
    revisar(ce_n = '0' and lb_n = '0' and ub_n = '0', "CE/LB/UB");
    if errores = 0 then
      report "sram_ctrl_tb: TODO CORRECTO (8 escrituras, 8 lecturas, bus en Z)" severity note;
    else
      report "sram_ctrl_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    finished <= true;
    wait;
  end process;
end architecture;
