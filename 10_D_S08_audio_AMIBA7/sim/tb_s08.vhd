library ieee; use ieee.std_logic_1164.all; use ieee.numeric_std.all;
entity tb_s08 is end entity;
architecture t of tb_s08 is
  signal clk : std_logic := '0';
  signal pb  : std_logic_vector(4 downto 0) := "00001";
  signal sw  : std_logic_vector(7 downto 0) := "00000000";
  signal led : std_logic_vector(7 downto 0);
  signal sck, cs_n, sdi : std_logic;
  signal dac : integer := 128;
  signal nfr, nbad : integer := 0;
  signal cmd, hi : integer := 0;
begin
  clk <= not clk after 10 ns;
  dut : entity work.amiba7_s08_top port map (CLK50=>clk, PB=>pb, SW=>sw, LED=>led,
        DAC_SCLK=>sck, DAC_CS_N=>cs_n, DAC_SDI=>sdi);
  -- esclavo SPI modo 0
  slv : process
    variable v : std_logic_vector(23 downto 0);
    variable n : integer;
    variable t_cs : time;
  begin
    wait until falling_edge(cs_n);
    t_cs := now; n := 0;
    loop
      wait until rising_edge(sck) or rising_edge(cs_n);
      exit when cs_n = '1';
      if n = 0 then assert now - t_cs >= 60 ns report "CS->SCK corto" severity failure; end if;
      v := v(22 downto 0) & sdi; n := n + 1;
    end loop;
    if n = 24 then
      cmd <= to_integer(unsigned(v(23 downto 16)));
      hi  <= to_integer(unsigned(v(15 downto 8)));
      dac <= to_integer(unsigned(v(7 downto 0)));
      nfr <= nfr + 1;
    else nbad <= nbad + 1; end if;
  end process;
  chk : process
    variable mn, mx, cr : integer; variable last : integer; variable t0, t1 : time;
  begin
    wait for 2 us; pb <= "00000";
    -- nota la (si 00): 352 -> 262.3 Hz ; mide cruces ascendentes por 128 durante 20 ms
    wait for 1 ms; mn := 255; mx := 0; cr := 0; last := dac;
    for i in 1 to 976 loop      -- 976 muestras = 20 ms
      wait on nfr; wait for 1 ns;
      if dac > mx then mx := dac; end if;
      if dac < mn then mn := dac; end if;
      if last < 128 and dac >= 128 then cr := cr + 1; end if;
      last := dac;
    end loop;
    report "min=" & integer'image(mn) & " max=" & integer'image(mx) & " cruces en 20ms=" & integer'image(cr);
    assert mx > 215 and mx < 225 and mn > 33 and mn < 43 report "amplitud" severity failure;
    assert cr >= 5 and cr <= 6 report "frecuencia (esperado 5.2 ciclos en 20 ms)" severity failure;
    assert cmd = 0 and hi = 0 report "cmd/hi" severity failure;
    sw <= "11000000"; wait for 1 ms; assert dac = 255 report "CC alto" severity failure;
    sw <= "10000000"; wait for 1 ms; assert dac = 0 report "CC bajo" severity failure;
    sw <= "00001000"; wait for 1 ms; assert dac = 128 report "mute" severity failure;
    assert nbad = 0 report "tramas incompletas" severity failure;
    report "tb_s08 OK, tramas=" & integer'image(nfr);
    wait;
  end process;
end architecture;
