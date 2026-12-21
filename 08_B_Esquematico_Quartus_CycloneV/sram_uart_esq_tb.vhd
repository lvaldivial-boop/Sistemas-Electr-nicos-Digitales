-- sram_uart_tb.vhd : banco de pruebas del sistema completo de la sesion 12.
-- Incluye una "PC" que envia comandos por UART a 115200 baudios y lee las respuestas,
-- y un modelo de la SRAM de 256K x 16. Revisa el mensaje de bienvenida, una escritura
-- (W1F3A,BEEF), una lectura (R1F3A) y la prueba completa (T), que debe dar PASS.
-- Son unos 75 ms simulados: tarda algo mas que las otras simulaciones.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sram_uart_esq_tb is
end entity;

architecture sim of sram_uart_esq_tb is
  constant T   : time := 20 ns;
  constant BIT_T : time := 434 * T;              -- 8.68 us a 115200 baudios
  signal clk   : std_logic := '0';
  signal key   : std_logic_vector(0 downto 0) := "0";
  signal ledr  : std_logic_vector(9 downto 0);
  signal ledg  : std_logic_vector(2 downto 0);
  signal rx_fpga : std_logic := '1';             -- de la PC al FPGA
  signal tx_fpga : std_logic;                    -- del FPGA a la PC
  signal sram_a  : std_logic_vector(17 downto 0);
  signal sram_d  : std_logic_vector(15 downto 0);
  signal ce_n, oe_n, we_n, lb_n, ub_n : std_logic;
  signal fin : boolean := false;
  -- lineas recibidas por la PC (visibles en la forma de onda)
  signal ultima : string(1 to 40) := (others => ' ');
  signal caracter : std_logic_vector(7 downto 0) := x"00";
  signal ok_hola, ok_w, ok_r, ok_pass : boolean := false;
  type mem_t is array (0 to 262143) of std_logic_vector(15 downto 0);
begin
  clk <= not clk after T / 2 when not fin else '0';

  dut : entity work.sram_uart_esq
    port map (CLOCK_50 => clk, KEY => key, LEDR => ledr, LEDG => ledg,
              UART_RX => rx_fpga, UART_TX => tx_fpga,
              SRAM_A => sram_a, SRAM_D => sram_d, SRAM_CE_N => ce_n, SRAM_OE_N => oe_n,
              SRAM_WE_N => we_n, SRAM_LB_N => lb_n, SRAM_UB_N => ub_n);

  -- modelo de la SRAM (el mismo de la sesion 10)
  sram : process (we_n, oe_n, sram_a, ce_n)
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

  -- PC, lado receptor: arma lineas de texto con lo que transmite el FPGA
  pc_rx : process
    variable linea : string(1 to 40);
    variable n : integer := 0;
    variable b : std_logic_vector(7 downto 0);
    function igual(l : string; nl : integer; s : string) return boolean is
    begin
      return nl = s'length and l(1 to nl) = s;
    end function;
  begin
    wait until falling_edge(tx_fpga);
    wait for BIT_T + BIT_T / 2;                  -- centro del bit 0
    for k in 0 to 7 loop
      b(k) := tx_fpga;
      wait for BIT_T;
    end loop;
    caracter <= b;
    if b = x"0A" or b = x"0D" then
      if n > 0 then
        report "PC recibe: " & linea(1 to n);
        ultima <= (others => ' ');
        ultima(1 to n) <= linea(1 to n);
        if igual(linea, n, "SRAM-UART listo. ? = ayuda") then ok_hola <= true; end if;
        if igual(linea, n, "W 01F3A <- BEEF") then ok_w <= true; end if;
        if igual(linea, n, "R 01F3A = BEEF") then ok_r <= true; end if;
        if igual(linea, n, "PASS: 0 errores") then ok_pass <= true; end if;
      end if;
      n := 0;
    elsif n < 40 then
      n := n + 1;
      linea(n) := character'val(to_integer(unsigned(b)));
    end if;
  end process;

  -- PC, lado transmisor: envia los comandos
  pc_tx : process
    procedure enviar(c : character) is
      variable b : std_logic_vector(7 downto 0);
    begin
      b := std_logic_vector(to_unsigned(character'pos(c), 8));
      rx_fpga <= '0'; wait for BIT_T;            -- bit de inicio
      for k in 0 to 7 loop
        rx_fpga <= b(k); wait for BIT_T;
      end loop;
      rx_fpga <= '1'; wait for BIT_T;            -- bit de paro
      wait for 3 * 10 * BIT_T;                   -- deja pasar el eco
    end procedure;
    procedure comando(s : string) is
    begin
      for k in s'range loop enviar(s(k)); end loop;
    end procedure;
    variable errores : integer := 0;
  begin
    key <= "0"; wait for 1 us; key <= "1";        -- KEY0: reset
    wait until ok_hola for 5 ms;
    if not ok_hola then report "ERROR: no llego la bienvenida" severity error; errores := errores + 1; end if;
    wait for 200 us;
    comando("W1F3A,BEEF" & character'val(13));
    wait until ok_w for 5 ms;
    if not ok_w then report "ERROR: respuesta de W" severity error; errores := errores + 1; end if;
    wait for 200 us;
    comando("R1F3A" & character'val(13));
    wait until ok_r for 5 ms;
    if not ok_r then report "ERROR: respuesta de R" severity error; errores := errores + 1; end if;
    wait for 200 us;
    comando("T");
    wait until ok_pass for 80 ms;
    if not ok_pass then report "ERROR: la prueba T no dio PASS" severity error; errores := errores + 1; end if;
    if ledg /= "010" then report "ERROR: LEDG deberia ser PASS (010)" severity error; errores := errores + 1; end if;
    if errores = 0 then
      report "sram_uart_esq_tb: TODO CORRECTO (bienvenida, W, R y prueba T = PASS)" severity note;
    else
      report "sram_uart_esq_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    wait for 100 us;
    fin <= true;
    wait;
  end process;
end architecture;
