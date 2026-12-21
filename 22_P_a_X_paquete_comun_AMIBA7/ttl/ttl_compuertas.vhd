-- ttl_compuertas.vhd : modelos de las compuertas 74LS00, 74LS02, 74LS04, 74LS08,
-- 74LS32 y 74LS86. Cada entidad representa un circuito integrado completo:
-- las cuatro (o seis) compuertas del chip se agrupan en vectores.
--   Indice 0 = compuerta 1 del chip (pines 1, 2 -> 3 en el 7400), etc.
-- Son combinacionales puras: sirven igual en Quartus, Vivado e ISE.
library ieee;
use ieee.std_logic_1164.all;

-- 74LS00: cuatro NAND de dos entradas
entity ttl7400 is
  port (a, b : in  std_logic_vector(3 downto 0);
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl7400 is
begin
  y <= not (a and b);
end architecture;

library ieee;
use ieee.std_logic_1164.all;
-- 74LS02: cuatro NOR de dos entradas
entity ttl7402 is
  port (a, b : in  std_logic_vector(3 downto 0);
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl7402 is
begin
  y <= not (a or b);
end architecture;

library ieee;
use ieee.std_logic_1164.all;
-- 74LS04: seis inversores
entity ttl7404 is
  port (a : in  std_logic_vector(5 downto 0);
        y : out std_logic_vector(5 downto 0));
end entity;
architecture rtl of ttl7404 is
begin
  y <= not a;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
-- 74LS08: cuatro AND de dos entradas
entity ttl7408 is
  port (a, b : in  std_logic_vector(3 downto 0);
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl7408 is
begin
  y <= a and b;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
-- 74LS32: cuatro OR de dos entradas
entity ttl7432 is
  port (a, b : in  std_logic_vector(3 downto 0);
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl7432 is
begin
  y <= a or b;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
-- 74LS86: cuatro XOR de dos entradas
entity ttl7486 is
  port (a, b : in  std_logic_vector(3 downto 0);
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl7486 is
begin
  y <= a xor b;
end architecture;
