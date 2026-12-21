-- ============================================================================
-- SAP-1 : Registro de instruccion (IR) - 8 bits
--   Li' = '0' -> carga el bus W en el flanco positivo
--   Nibble alto (opcode)   -> controlador-secuenciador
--   Nibble bajo (operando) -> bus W cuando Ei' = '0' (multiplexado en sap1_core)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity instruction_register is
    port (
        clk     : in  std_logic;
        en_r    : in  std_logic;
        clr     : in  std_logic;
        li_n    : in  std_logic;
        w_bus   : in  std_logic_vector(7 downto 0);
        opcode  : out std_logic_vector(3 downto 0);
        operand : out std_logic_vector(3 downto 0)
    );
end entity;

architecture rtl of instruction_register is
    signal r : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                r <= (others => '0');
            elsif en_r = '1' and li_n = '0' then
                r <= w_bus;
            end if;
        end if;
    end process;
    opcode  <= r(7 downto 4);
    operand <= r(3 downto 0);
end architecture;
