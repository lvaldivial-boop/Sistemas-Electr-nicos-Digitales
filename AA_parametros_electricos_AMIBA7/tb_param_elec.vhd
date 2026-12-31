library ieee; use ieee.std_logic_1164.all;
entity tb is end entity;
architecture t of tb is
 signal c,s:std_logic:='0'; signal g:std_logic_vector(2 downto 0); signal fin:boolean:=false;
begin
 u:entity work.param_elec port map(c,s,g);
 process begin while not fin loop c<='0'; wait for 10 ns; c<='1'; wait for 10 ns; end loop; wait; end process;
 process variable t0:time; begin
  wait for 5 ns; assert g(1 downto 0)="00" severity failure; s<='1'; wait for 5 ns; assert g(1 downto 0)="11" severity failure;
  wait until rising_edge(g(2)); t0:=now; wait until rising_edge(g(2)); assert now-t0=1 us report "periodo" severity failure;
  report "TODO CORRECTO"; fin<=true; wait; end process;
end architecture;
