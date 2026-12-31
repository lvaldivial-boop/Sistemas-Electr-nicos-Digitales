library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
entity tb_s07 is end entity;
architecture t of tb_s07 is
  signal clk : std_logic := '0';
  signal pb  : std_logic_vector(4 downto 0) := "00001";
  signal sw  : std_logic_vector(7 downto 0) := x"5A";
  signal led : std_logic_vector(7 downto 0);
  signal rx, tx : std_logic := '1';
  constant BIT_T : time := 8680 ns;
  signal got : std_logic_vector(7 downto 0) := (others=>'0');
  signal ngot : integer := 0;
begin
  clk <= not clk after 10 ns;
  dut : entity work.amiba7_s07_top generic map (VARIANTE => 2)
    port map (CLK50=>clk, PB=>pb, SW=>sw, LED=>led, UART_RX=>rx, UART_TX=>tx);
  stim : process
    procedure send(b : std_logic_vector(7 downto 0)) is begin
      rx <= '0'; wait for BIT_T;
      for i in 0 to 7 loop rx <= b(i); wait for BIT_T; end loop;
      rx <= '1'; wait for BIT_T;
    end procedure;
  begin
    wait for 1 us; pb <= "00000"; wait for 1 us;
    send(x"41");
    wait for 150 us;
    assert led = x"41" report "LED != 0x41" severity failure;
    pb(1) <= '1'; wait for 1 us; pb(1) <= '0';   -- PB2: envia SW
    wait for 300 us;
    report "fin tb_s07 eco ok, LED=" & integer'image(ngot);
    wait;
  end process;
  mon : process
  begin
    loop
      wait until falling_edge(tx);
      wait for BIT_T*1.5;
      for i in 0 to 7 loop got(i) <= tx; wait for BIT_T; end loop;
      wait for 1 ns;
      ngot <= ngot + 1;
      report "TX byte = " & integer'image(to_integer(unsigned(got)));
    end loop;
  end process;
end architecture;
