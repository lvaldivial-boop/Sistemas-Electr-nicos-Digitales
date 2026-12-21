-- divisor_seq.vhd : division entera sin signo por restas sucesivas (restauracion).
-- Tarda WN ciclos de reloj. 'listo' es un pulso de un ciclo con el cociente valido.
-- El divisor no debe ser 0.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity divisor_seq is
  generic (
    WN : positive := 40;   -- bits del dividendo y del cociente
    WD : positive := 32    -- bits del divisor
  );
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    inicio    : in  std_logic;                 -- pulso: toma dividendo y divisor
    dividendo : in  unsigned(WN-1 downto 0);
    divisor   : in  unsigned(WD-1 downto 0);
    cociente  : out unsigned(WN-1 downto 0);
    listo     : out std_logic
  );
end entity;

architecture rtl of divisor_seq is
  signal r       : unsigned(WD downto 0) := (others => '0');    -- residuo
  signal q       : unsigned(WN-1 downto 0) := (others => '0');  -- cociente
  signal d       : unsigned(WD downto 0) := (others => '0');
  signal k       : natural range 0 to WN := 0;
  signal ocupado : std_logic := '0';
begin
  process(clk)
    variable rt : unsigned(WD downto 0);
  begin
    if rising_edge(clk) then
      listo <= '0';
      if rst = '1' then
        ocupado <= '0';
        k       <= 0;
      elsif ocupado = '0' then
        if inicio = '1' then
          q       <= dividendo;
          r       <= (others => '0');
          d       <= '0' & divisor;
          k       <= WN;
          ocupado <= '1';
        end if;
      else
        rt := r(WD-1 downto 0) & q(WN-1);      -- baja el siguiente bit
        if rt >= d then
          r <= rt - d;
          q <= q(WN-2 downto 0) & '1';
        else
          r <= rt;
          q <= q(WN-2 downto 0) & '0';
        end if;
        if k = 1 then
          ocupado <= '0';
          listo   <= '1';
        end if;
        k <= k - 1;
      end if;
    end if;
  end process;
  cociente <= q;
end architecture;
