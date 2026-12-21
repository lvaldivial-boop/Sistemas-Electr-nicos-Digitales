-- ============================================================================
-- SAP-1 : Contador de programa (PC) - 4 bits
-- Malvino & Brown, "Digital Computer Electronics", Cap. 10
--   Cp = '1' -> incrementa en el flanco positivo del reloj
--   Ep = '1' -> el PC se coloca en el bus W (el multiplexado se hace en sap1_core)
--   CLR      -> PC = 0000
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity program_counter is
    port (
        clk    : in  std_logic;                     -- reloj del sistema (50 MHz)
        en_r   : in  std_logic;                     -- habilitacion "flanco positivo" del reloj SAP-1
        clr    : in  std_logic;
        cp     : in  std_logic;
        pc_out : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of program_counter is
    signal pc : unsigned(3 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                pc <= (others => '0');
            elsif en_r = '1' and cp = '1' then
                pc <= pc + 1;
            end if;
        end if;
    end process;
    pc_out <= std_logic_vector(pc);
end architecture;
