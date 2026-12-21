-- i2c_wr_tb.vhd : banco de pruebas del maestro I2C de solo escritura (sesion 8).
-- Un esclavo simulado (como el CODEC SSM2603) responde ACK, captura los 27
-- bits de cada transaccion y el banco revisa direccion 34h y los dos bytes.
-- Al final se apaga el esclavo para comprobar que ack_err detecta la falta de ACK.
library ieee;
use ieee.std_logic_1164.all;

entity i2c_wr_tb is
end entity;

architecture sim of i2c_wr_tb is
  constant T : time := 20 ns;                 -- 50 MHz
  signal clk      : std_logic := '0';
  signal rst_n    : std_logic := '0';
  signal start    : std_logic := '0';
  signal dev_addr : std_logic_vector(7 downto 0) := x"34";
  signal word     : std_logic_vector(15 downto 0) := (others => '0');
  signal busy     : std_logic;
  signal ack_err  : std_logic;
  signal scl      : std_logic;
  signal sda      : std_logic;
  signal sda_s    : std_logic := 'Z';         -- lo que maneja el esclavo
  signal responder : boolean := true;         -- el esclavo contesta ACK
  signal capt     : std_logic_vector(26 downto 0) := (others => '0');
  signal fin      : boolean := false;
begin
  clk <= not clk after T / 2 when not fin else '0';

  sda <= 'H';                                 -- resistencia de pull-up
  sda <= sda_s;                               -- esclavo: '0' o 'Z'

  dut : entity work.i2c_wr
    port map (clk => clk, rst_n => rst_n, start => start, dev_addr => dev_addr,
              word => word, busy => busy, ack_err => ack_err, scl => scl, sda => sda);

  -- esclavo simulado
  esclavo : process
    variable bits : std_logic_vector(26 downto 0);
  begin
    sda_s <= 'Z';
    wait until falling_edge(sda) and to_x01(scl) = '1';   -- condicion START
    for n in 0 to 26 loop
      wait until rising_edge(scl);
      bits(26 - n) := to_x01(sda);
      wait until falling_edge(scl);
      if n = 7 or n = 16 or n = 25 then       -- terminaron 8 bits: ACK en el 9.o
        if responder then
          sda_s <= '0';
        end if;
      elsif n = 8 or n = 17 or n = 26 then    -- soltar SDA despues del ACK
        sda_s <= 'Z';
      end if;
    end loop;
    capt <= bits;
  end process;

  principal : process
    variable errores : integer := 0;

    procedure escribir(w : std_logic_vector(15 downto 0)) is
    begin
      wait until rising_edge(clk);
      word  <= w;
      start <= '1';
      wait until rising_edge(clk);
      start <= '0';
      wait until busy = '0';
      wait for 1 us;
    end procedure;

    procedure revisar(w : std_logic_vector(15 downto 0); nombre : string) is
    begin
      if capt(26 downto 19) /= x"34" then
        report nombre & ": direccion incorrecta" severity error; errores := errores + 1;
      end if;
      if capt(17 downto 10) /= w(15 downto 8) or capt(8 downto 1) /= w(7 downto 0) then
        report nombre & ": datos incorrectos" severity error; errores := errores + 1;
      end if;
    end procedure;

  begin
    rst_n <= '0';
    wait for 200 ns;
    rst_n <= '1';
    wait for 2 us;
    escribir(x"1E00"); revisar(x"1E00", "R15 reset");
    escribir(x"0E42"); revisar(x"0E42", "R7 interfaz I2S");
    if ack_err /= '0' then
      report "ack_err se encendio aunque el esclavo respondio" severity error; errores := errores + 1;
    end if;
    responder <= false;                       -- esclavo mudo: no hay ACK
    escribir(x"1201");
    if ack_err /= '1' then
      report "ack_err no detecto la falta de ACK" severity error; errores := errores + 1;
    end if;
    if errores = 0 then
      report "i2c_wr_tb: TODO CORRECTO" severity note;
    else
      report "i2c_wr_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
