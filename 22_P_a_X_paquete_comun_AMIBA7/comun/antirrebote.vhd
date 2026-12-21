-- antirrebote.vhd : sincroniza una entrada mecanica (boton o switch) con dos
-- flip-flops y solo acepta un cambio si el nivel se mantiene estable MS
-- milisegundos. La salida es un nivel limpio y sincrono a clk.
library ieee;
use ieee.std_logic_1164.all;

entity antirrebote is
  generic (CLK_HZ : natural := 50_000_000;
           MS     : natural := 20);
  port (clk : in  std_logic;
        x   : in  std_logic;      -- entrada asincrona
        y   : out std_logic);     -- nivel filtrado
end entity;

architecture rtl of antirrebote is
  constant N : natural := (CLK_HZ / 1000) * MS;
  signal s1, s2 : std_logic := '0';
  signal est    : std_logic := '0';
  signal cnt    : natural range 0 to N := 0;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      s1 <= x;
      s2 <= s1;
      if s2 = est then
        cnt <= 0;
      elsif cnt = N then
        est <= s2;
        cnt <= 0;
      else
        cnt <= cnt + 1;
      end if;
    end if;
  end process;
  y <= est;
end architecture;

library ieee;
use ieee.std_logic_1164.all;

-- flanco.vhd (en el mismo archivo): pulso de un ciclo en el flanco de subida
-- de una senal que ya es sincrona a clk.
entity flanco is
  port (clk : in  std_logic;
        x   : in  std_logic;
        p   : out std_logic);
end entity;

architecture rtl of flanco is
  signal ant : std_logic := '0';
begin
  process(clk)
  begin
    if rising_edge(clk) then
      ant <= x;
    end if;
  end process;
  p <= x and not ant;
end architecture;
