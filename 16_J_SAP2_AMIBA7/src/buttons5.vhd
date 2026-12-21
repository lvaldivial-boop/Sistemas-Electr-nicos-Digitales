-- ============================================================================
-- 5 botones con antirrebote
--   ACTIVE_LOW = true para tarjetas cuyos botones dan '0' al presionar
--   (la mayoria de las tarjetas Cyclone IV economicas). Amiba7: false.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity buttons5 is
    generic (
        CLK_HZ     : natural := 50_000_000;
        ACTIVE_LOW : boolean := true
    );
    port (
        clk : in  std_logic;
        pb  : in  std_logic_vector(4 downto 0);
        lvl : out std_logic_vector(4 downto 0);
        pls : out std_logic_vector(4 downto 0)
    );
end entity;

architecture rtl of buttons5 is
    signal pb_i : std_logic_vector(4 downto 0);
begin
    pb_i <= not pb when ACTIVE_LOW else pb;

    g : for i in 0 to 4 generate
        u : entity work.debounce
            generic map (CLK_HZ => CLK_HZ, MS => 20)
            port map (clk => clk, btn => pb_i(i), level => lvl(i), pulse => pls(i));
    end generate;
end architecture;
