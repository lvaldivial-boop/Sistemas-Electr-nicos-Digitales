-- boton_pulso.vhd  (Apendice Z, AMIBA 7)
-- Sincroniza un boton de la AMIBA 7 ('1' al oprimir, con resistencia de
-- bajada), elimina el rebote (10 ms estable a 50 MHz) y entrega:
--   nivel: el boton limpio      pulso: un ciclo al oprimirlo
library ieee;
use ieee.std_logic_1164.all;

entity boton_pulso is
  generic (CUENTA : positive := 500_000);
  port (
    clk   : in  std_logic;
    boton : in  std_logic;
    nivel : out std_logic;
    pulso : out std_logic
  );
end entity boton_pulso;

architecture rtl of boton_pulso is
  signal s1, s2, estable, ant : std_logic := '0';
  signal c : natural range 0 to CUENTA := 0;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      s1 <= boton; s2 <= s1;
      if s2 = estable then
        c <= 0;
      elsif c = CUENTA then
        estable <= s2; c <= 0;
      else
        c <= c + 1;
      end if;
      ant <= estable;
    end if;
  end process;
  nivel <= estable;
  pulso <= estable and not ant;
end architecture rtl;
