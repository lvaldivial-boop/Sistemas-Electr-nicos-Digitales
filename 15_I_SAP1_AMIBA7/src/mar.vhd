-- ============================================================================
-- SAP-1 : Registro de direcciones de memoria (MAR) - 4 bits
--   Lm' = '0' -> carga los 4 bits bajos del bus W en el flanco positivo
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity mar is
    port (
        clk      : in  std_logic;
        en_r     : in  std_logic;
        clr      : in  std_logic;
        lm_n     : in  std_logic;
        w_bus    : in  std_logic_vector(7 downto 0);
        addr_out : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of mar is
    signal r : std_logic_vector(3 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                r <= (others => '0');
            elsif en_r = '1' and lm_n = '0' then
                r <= w_bus(3 downto 0);
            end if;
        end if;
    end process;
    addr_out <= r;
end architecture;
