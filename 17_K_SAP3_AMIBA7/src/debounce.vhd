-- ============================================================================
-- Antirrebote + detector de flanco de subida para push buttons
--   Botones de la Amiba7: pull-down -> '1' al presionar
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity debounce is
    generic (
        CLK_HZ : natural := 50_000_000;
        MS     : natural := 20
    );
    port (
        clk   : in  std_logic;
        btn   : in  std_logic;
        level : out std_logic;   -- nivel estable
        pulse : out std_logic    -- un ciclo de reloj al presionar
    );
end entity;

architecture rtl of debounce is
    constant LIMIT : natural := (CLK_HZ / 1000) * MS;
    signal s0, s1  : std_logic := '0';
    signal stable  : std_logic := '0';
    signal prev    : std_logic := '0';
    signal cnt     : natural range 0 to LIMIT := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            s0 <= btn;          -- sincronizador
            s1 <= s0;
            if s1 = stable then
                cnt <= 0;
            elsif cnt = LIMIT then
                stable <= s1;
                cnt    <= 0;
            else
                cnt <= cnt + 1;
            end if;
            prev <= stable;
        end if;
    end process;
    level <= stable;
    pulse <= stable and not prev;
end architecture;
