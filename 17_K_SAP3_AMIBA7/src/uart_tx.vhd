-- ============================================================================
-- Transmisor UART 8N1
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity uart_tx is
    generic (
        CLK_HZ : natural := 50_000_000;
        BAUD   : natural := 115_200
    );
    port (
        clk   : in  std_logic;
        data  : in  std_logic_vector(7 downto 0);
        start : in  std_logic;
        busy  : out std_logic;
        tx    : out std_logic
    );
end entity;

architecture rtl of uart_tx is
    constant BIT_T : natural := CLK_HZ / BAUD;
    signal sh   : std_logic_vector(9 downto 0) := (others => '1');
    signal cnt  : natural range 0 to BIT_T := 0;
    signal nb   : natural range 0 to 10 := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if nb = 0 then
                if start = '1' then
                    sh  <= '1' & data & '0';     -- stop & dato & start
                    nb  <= 10;
                    cnt <= 0;
                end if;
            else
                if cnt = BIT_T - 1 then
                    cnt <= 0;
                    sh  <= '1' & sh(9 downto 1);
                    nb  <= nb - 1;
                else
                    cnt <= cnt + 1;
                end if;
            end if;
        end if;
    end process;
    tx   <= sh(0) when nb /= 0 else '1';
    busy <= '1' when nb /= 0 or start = '1' else '0';
end architecture;
