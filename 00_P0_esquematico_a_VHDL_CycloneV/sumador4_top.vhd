-- sumador4_top.vhd : sumador de 4 bits estructural para la Cyclone V GX.
-- A = SW[3..0], B = SW[7..4], acarreo de entrada = KEY[1] oprimido.
-- Suma en LEDR[3..0] y acarreo de salida en LEDR[4].
library ieee;
use ieee.std_logic_1164.all;

entity sumador4_top is
  port (
    SW   : in  std_logic_vector(7 downto 0);
    KEY  : in  std_logic_vector(1 downto 0);   -- activos en bajo; KEY(0) sin uso
    LEDR : out std_logic_vector(7 downto 0)
  );
end entity sumador4_top;

architecture estructural of sumador4_top is
  component full_adder is
    port (
      a, b, cin : in  std_logic;
      s, cout   : out std_logic
    );
  end component;
  signal c : std_logic_vector(4 downto 0);     -- acarreos entre celdas
begin
  c(0) <= not KEY(1);                 -- el NOT del esquematico

  fa0 : full_adder port map (a => SW(0), b => SW(4), cin => c(0),
                             s => LEDR(0), cout => c(1));
  fa1 : full_adder port map (a => SW(1), b => SW(5), cin => c(1),
                             s => LEDR(1), cout => c(2));
  fa2 : full_adder port map (a => SW(2), b => SW(6), cin => c(2),
                             s => LEDR(2), cout => c(3));
  fa3 : full_adder port map (a => SW(3), b => SW(7), cin => c(3),
                             s => LEDR(3), cout => c(4));

  -- Reto (paso 6): comentar fa0 a fa3 y quitar el comentario a estas lineas.
  -- celdas : for i in 0 to 3 generate
  --   fa : full_adder port map (a => SW(i), b => SW(i+4), cin => c(i),
  --                             s => LEDR(i), cout => c(i+1));
  -- end generate celdas;

  LEDR(4) <= c(4);
  LEDR(7 downto 5) <= "000";          -- LED sin uso, apagados
end architecture estructural;
