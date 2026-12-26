-- risc_top.vhd  (Z.4)  Cyclone V GX Starter Kit
-- KEY[0] reinicia (activo en bajo). SW[5] = 0: corre a 50 MHz; SW[5] = 1:
-- paso a paso, una instruccion cada vez que se oprime KEY[1].
-- LEDR[7..0]: SW[4] = 1 ciclos ejecutados; si no, SW[3] = 1 resultado M[20];
-- si no, el registro r(SW[2..0]). LEDG[0] = HALT.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity risc_top is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(1 downto 0);
    SW       : in  std_logic_vector(5 downto 0);
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity risc_top;

architecture rtl of risc_top is
  signal rst_s1, rst : std_logic := '1';
  signal k1_s1, k1_s2, k1_ant : std_logic := '1';
  signal paso, en : std_logic;
  signal r_sel, res : std_logic_vector(7 downto 0);
  signal cyc : unsigned(15 downto 0);
begin
  process (CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      rst_s1 <= not KEY(0);  rst <= rst_s1;
      k1_s1  <= KEY(1);      k1_s2 <= k1_s1;  k1_ant <= k1_s2;
    end if;
  end process;
  paso <= k1_ant and not k1_s2;                  -- un pulso al oprimir KEY[1]
  en   <= paso when SW(5) = '1' else '1';

  u_cpu : entity work.risc8
    port map (clk => CLOCK_50, rst => rst, en => en, sel_reg => SW(2 downto 0),
              reg_out => r_sel, resul => res, pc_out => open, ciclos => cyc,
              halt => LEDG(0));

  LEDR <= std_logic_vector(cyc(7 downto 0)) when SW(4) = '1' else
          res   when SW(3) = '1' else
          r_sel;
end architecture rtl;
