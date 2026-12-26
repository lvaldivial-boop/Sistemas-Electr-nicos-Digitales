-- vm_top.vhd  (Z.2)  Cyclone V GX Starter Kit
-- KEY[0] (activo en bajo) reinicia; al soltarlo corre el patron de SW[1..0].
-- SW[3..2] elige que se ve en LEDR[7..0]:
--   00 aciertos de TLB   01 fallos de TLB   10 fallos de pagina   11 ciclos / 64
-- LEDG[0] se enciende al terminar.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vm_top is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(0 downto 0);
    SW       : in  std_logic_vector(3 downto 0);
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity vm_top;

architecture rtl of vm_top is
  signal rst_s1, rst : std_logic := '1';
  signal th, tm, pf, cyc : unsigned(15 downto 0);
  signal fin : std_logic;

  function sat8(x : unsigned(15 downto 0)) return std_logic_vector is
  begin
    if x > 255 then return x"FF"; else return std_logic_vector(x(7 downto 0)); end if;
  end function;
begin
  process (CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      rst_s1 <= not KEY(0);
      rst    <= rst_s1;
    end if;
  end process;

  u_sis : entity work.sistema_vm
    generic map (LAT => 40)
    port map (clk => CLOCK_50, rst => rst, patron => SW(1 downto 0),
              n_tlb_hit => th, n_tlb_mis => tm, n_pf => pf, n_ciclos => cyc,
              listo => fin, dbg_ack => open, dbg_vaddr => open, dbg_data => open);

  with SW(3 downto 2) select
    LEDR <= sat8(th)                            when "00",
            sat8(tm)                            when "01",
            sat8(pf)                            when "10",
            std_logic_vector(cyc(13 downto 6))  when others;
  LEDG(0) <= fin;
end architecture rtl;
