-- amiba7_contador_top.vhd : segundero con contador binario de 7 bits en la AMIBA 7.
--   LED1..LED7 = conteo[0..6] (binario, +1 cada segundo; LED1 es el bit menos significativo)
--   LED8       = pulso (alto durante ~0.33 s de cada segundo)
--   PB1        = reset (pone el conteo en 0)  [agregado: el original no tiene reset]
library ieee;
use ieee.std_logic_1164.all;

entity amiba7_contador_top is
  port (
    CLK50 : in  std_logic;
    PB1   : in  std_logic;
    LED   : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of amiba7_contador_top is
  signal pulso  : std_logic;
  signal conteo : std_logic_vector(6 downto 0);
  signal r1, r2 : std_logic := '0';
begin
  process (CLK50)                       -- sincroniza el boton (evita metaestabilidad)
  begin
    if rising_edge(CLK50) then
      r1 <= PB1;
      r2 <= r1;
    end if;
  end process;

  u : entity work.nuevo
    generic map (LIMIT => 49_999_999, PULSE_BIT => 25, RIPPLE => false)
    port map (clk => CLK50, rst => r2, pulso => pulso, conteo => conteo);

  LED <= pulso & conteo;
end architecture;
