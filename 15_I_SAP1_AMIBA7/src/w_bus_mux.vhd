-- ============================================================================
-- SAP-1 : Bus W (equivalente a los buffers de tres estados del libro)
--   Ep -> PC, CE' -> RAM, Ei' -> IR(3..0), Ea -> A, Eu -> sumador-restador
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity w_bus_mux is
    port (
        ep      : in  std_logic;
        ce_n    : in  std_logic;
        ei_n    : in  std_logic;
        ea      : in  std_logic;
        eu      : in  std_logic;
        pc      : in  std_logic_vector(3 downto 0);
        ram_q   : in  std_logic_vector(7 downto 0);
        operand : in  std_logic_vector(3 downto 0);
        acc     : in  std_logic_vector(7 downto 0);
        alu     : in  std_logic_vector(7 downto 0);
        w_bus   : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of w_bus_mux is
begin
    w_bus <= "0000" & pc      when ep   = '1' else
             ram_q            when ce_n = '0' else
             "0000" & operand when ei_n = '0' else
             acc              when ea   = '1' else
             alu              when eu   = '1' else
             (others => '0');
end architecture;
