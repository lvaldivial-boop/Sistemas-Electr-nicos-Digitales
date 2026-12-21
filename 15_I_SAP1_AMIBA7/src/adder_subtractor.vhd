-- ============================================================================
-- SAP-1 : Sumador-restador (complemento a 2), asincrono
--   Su = '0' -> S = A + B
--   Su = '1' -> S = A - B  (A + B' + 1)
--   Eu = '1' -> S al bus W (multiplexado en sap1_core)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity adder_subtractor is
    port (
        a  : in  std_logic_vector(7 downto 0);
        b  : in  std_logic_vector(7 downto 0);
        su : in  std_logic;
        s  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of adder_subtractor is
begin
    s <= std_logic_vector(unsigned(a) - unsigned(b)) when su = '1' else
         std_logic_vector(unsigned(a) + unsigned(b));
end architecture;
