-- param_elec.vhd : senales de prueba para medir los pines de la AMIBA 7.
-- gpio(0) y gpio(1) copian a SW1 (DRIVE de 12 y 4 mA, ver el .xdc);
-- gpio(2) entrega una onda cuadrada de 1 MHz para medir retardos.
library ieee;
use ieee.std_logic_1164.all;

entity param_elec is
  port (
    clk50 : in  std_logic;                     -- 50 MHz
    sw1   : in  std_logic;
    gpio  : out std_logic_vector(2 downto 0)
  );
end entity;

architecture rtl of param_elec is
  signal cnt  : integer range 0 to 24 := 0;
  signal onda : std_logic := '0';
begin
  process (clk50)
  begin
    if rising_edge(clk50) then
      if cnt = 24 then                         -- 25 ciclos = 500 ns
        cnt  <= 0;
        onda <= not onda;
      else
        cnt <= cnt + 1;
      end if;
    end if;
  end process;
  gpio(0) <= sw1;
  gpio(1) <= sw1;
  gpio(2) <= onda;
end architecture;
