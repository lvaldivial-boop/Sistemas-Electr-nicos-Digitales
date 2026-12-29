-- full_adder.vhd : sumador completo de 1 bit (Practica 0, Figura 0.1).
-- Cada linea de la arquitectura es una compuerta o un cable del esquematico.
library ieee;
use ieee.std_logic_1164.all;

entity full_adder is
  port (
    a, b, cin : in  std_logic;
    s, cout   : out std_logic
  );
end entity full_adder;

architecture flujo of full_adder is
  signal p : std_logic;             -- a xor b: el "cable" entre las dos XOR
begin
  p    <= a xor b;                  -- XOR 1
  s    <= p xor cin;                -- XOR 2
  cout <= (a and b) or (p and cin); -- AND 1, AND 2 y OR
end architecture flujo;
