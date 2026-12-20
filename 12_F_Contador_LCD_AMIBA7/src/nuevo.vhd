-- nuevo.vhd : entidad NUEVO (traduccion de NUEVO.tdf, el modulo superior del proyecto "contador").
--   segundero (RELOJ_S) -> q[25] = pulso ; cuenta (contador_JK) cuenta los pulsos -> conteo[6..0].
library ieee;
use ieee.std_logic_1164.all;

entity nuevo is
  generic (
    LIMIT     : natural := 49_999_999;       -- original: 35_000_000
    PULSE_BIT : natural := 25;
    RIPPLE    : boolean := false
  );
  port (
    clk    : in  std_logic;
    rst    : in  std_logic := '0';
    pulso  : out std_logic;
    conteo : out std_logic_vector(6 downto 0)
  );
end entity;

architecture rtl of nuevo is
  signal p : std_logic;
begin
  segundero : entity work.reloj_s
    generic map (LIMIT => LIMIT, PULSE_BIT => PULSE_BIT)
    port map (clock => clk, rst => rst, q => p);

  cuenta : entity work.contador_jk
    generic map (RIPPLE => RIPPLE)
    port map (clk => clk, reloj => p, rst => rst, q => conteo);

  pulso <= p;
end architecture;
