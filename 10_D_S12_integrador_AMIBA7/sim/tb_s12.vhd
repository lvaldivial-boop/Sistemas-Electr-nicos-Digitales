library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
entity tb_s12 is end entity;
architecture t of tb_s12 is
  signal clk : std_logic := '0';
  signal pb  : std_logic_vector(4 downto 0) := "00001";
  signal led : std_logic_vector(7 downto 0);
  signal rx, tx : std_logic := '1';
  constant BIT_T : time := 8680 ns;
  signal buf : string(1 to 4000) := (others => ' ');
  signal n : integer := 0;
  function has(buf : string; s : string) return boolean is
  begin
    for i in 1 to buf'length - s'length + 1 loop
      if buf(i to i + s'length - 1) = s then return true; end if;
    end loop;
    return false;
  end function;
begin
  clk <= not clk after 10 ns;
  dut : entity work.amiba7_s12_top port map (CLK50=>clk, PB=>pb, LED=>led, UART_RX=>rx, UART_TX=>tx);
  mon : process
    variable v : std_logic_vector(7 downto 0);
  begin
    loop
      wait until falling_edge(tx);
      wait for BIT_T*1.5;
      for i in 0 to 7 loop v(i) := tx; wait for BIT_T; end loop;
      if n < 4000 then buf(n+1) <= character'val(to_integer(unsigned(v))); n <= n + 1; end if;
    end loop;
  end process;
  stim : process
    procedure send(b : character) is
      variable x : std_logic_vector(7 downto 0) := std_logic_vector(to_unsigned(character'pos(b),8));
    begin
      rx <= '0'; wait for BIT_T;
      for i in 0 to 7 loop rx <= x(i); wait for BIT_T; end loop;
      rx <= '1'; wait for BIT_T;
    end procedure;
    procedure cmd(s : string) is begin
      for i in s'range loop send(s(i)); wait for 100 us; end loop;
      send(character'val(13)); wait for 2 ms;
    end procedure;
  begin
    wait for 2 us; pb <= "00000"; wait for 3 ms;
    assert has(buf, "MEM-UART listo") report "sin saludo" severity failure;
    cmd("W1F3A,BEEF");  cmd("R1F3A");
    assert has(buf, "BEEF") report "R/W fallo" severity failure;
    report "W/R OK";
    send('T'); wait until led(0) = '1' for 5 ms; wait until led(0) = '0' for 60 ms;
    wait for 3 ms;
    assert has(buf, "PASS: 0 errores") and led(1) = '1' report "T no dio PASS" severity failure;
    report "T PASS OK";
    send('F'); wait for 5 ms; assert has(buf, "Falla=1") report "F no muestra Falla=1" severity failure; send('T'); wait until led(0) = '1' for 5 ms; wait until led(0) = '0' for 60 ms;
    wait for 3 ms;
    report "buf=[" & buf(1 to n) & "] led=" & integer'image(to_integer(unsigned(led)));
    assert has(buf, "FAIL: errores=") and led(2) = '1' report "falla no detectada" severity failure;
    report "FAIL con falla OK";
    report "tb_s12 OK";
    wait;
  end process;
end architecture;
