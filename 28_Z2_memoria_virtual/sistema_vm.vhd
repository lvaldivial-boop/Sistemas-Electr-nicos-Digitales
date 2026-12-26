-- sistema_vm.vhd  (Z.2)  generador + memoria virtual + contadores
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sistema_vm is
  generic (LAT : positive := 40);
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    patron    : in  std_logic_vector(1 downto 0);
    n_tlb_hit : out unsigned(15 downto 0);
    n_tlb_mis : out unsigned(15 downto 0);
    n_pf      : out unsigned(15 downto 0);
    n_ciclos  : out unsigned(15 downto 0);
    listo     : out std_logic;
    dbg_ack   : out std_logic;
    dbg_vaddr : out std_logic_vector(11 downto 0);
    dbg_data  : out std_logic_vector(7 downto 0)
  );
end entity sistema_vm;

architecture estructural of sistema_vm is
  signal req, ack, th, tm, f, fin : std_logic;
  signal va : std_logic_vector(11 downto 0);
  signal d  : std_logic_vector(7 downto 0);
  signal c_th, c_tm, c_pf, c_cyc : unsigned(15 downto 0) := (others => '0');
begin
  u_gen : entity work.gen_vm
    port map (clk => clk, rst => rst, patron => patron, req => req,
              vaddr => va, ack => ack, listo => fin);
  u_vm : entity work.memoria_virtual
    generic map (LAT => LAT)
    port map (clk => clk, rst => rst, req => req, vaddr => va, ack => ack,
              data => d, tlb_hit => th, tlb_miss => tm, pf => f);

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        c_th <= (others => '0'); c_tm <= (others => '0');
        c_pf <= (others => '0'); c_cyc <= (others => '0');
      else
        if th  = '1' then c_th  <= c_th + 1;  end if;
        if tm  = '1' then c_tm  <= c_tm + 1;  end if;
        if f   = '1' then c_pf  <= c_pf + 1;  end if;
        if req = '1' then c_cyc <= c_cyc + 1; end if;
      end if;
    end if;
  end process;

  n_tlb_hit <= c_th; n_tlb_mis <= c_tm; n_pf <= c_pf; n_ciclos <= c_cyc; listo <= fin;
  dbg_ack <= ack; dbg_vaddr <= va; dbg_data <= d;
end architecture estructural;
