library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
entity tb_s10 is end entity;
architecture t of tb_s10 is
  signal clk : std_logic := '0';
  signal pb  : std_logic_vector(4 downto 0) := "00001";
  signal sw  : std_logic_vector(7 downto 0) := x"00";
  signal led : std_logic_vector(7 downto 0);
begin
  clk <= not clk after 10 ns;
  dut : entity work.amiba7_s10_top port map (CLK50=>clk, PB=>pb, SW=>sw, LED=>led);
  process
    procedure press(n : integer) is begin
      pb(n) <= '1'; wait for 1 us; pb(n) <= '0'; wait for 1 us; end procedure;
    procedure run_auto(patron : std_logic_vector(1 downto 0); falla : std_logic) is begin
      sw <= '0' & falla & "0000" & patron;
      press(0 + 1);                       -- PB2: inicia
      wait for 100 us;
      assert led(0) = '1' report "no arranco" severity failure;
      wait until led(0) = '0' for 40 ms;
      assert led(0) = '0' report "no termino" severity failure;
    end procedure;
  begin
    wait for 2 us; pb <= "00000"; wait for 2 us;
    for p in 0 to 3 loop
      run_auto(std_logic_vector(to_unsigned(p,2)), '0');
      assert led(1) = '1' and led(2) = '0' and led(7 downto 3) = "00000"
        report "patron " & integer'image(p) & " no PASS: led=" & integer'image(to_integer(unsigned(led))) severity failure;
      report "patron " & integer'image(p) & " PASS";
    end loop;
    run_auto("11", '1');
    assert led(2) = '1' and led(1) = '0' and led(7 downto 3) = "00001"
      report "falla no detectada: led=" & integer'image(to_integer(unsigned(led))) severity failure;
    report "falla inyectada detectada (1 error)";
    -- manual: SW7=1, dir 3, escribe (PB3) y lee (PB4)
    sw <= "10110011"; press(2); wait for 5 us; sw <= "10000011"; press(3); wait for 5 us;
    assert led(7 downto 3) = "11100" report "lectura manual: led=" & integer'image(to_integer(unsigned(led))) severity failure;
    report "tb_s10 OK";
    wait;
  end process;
end architecture;
