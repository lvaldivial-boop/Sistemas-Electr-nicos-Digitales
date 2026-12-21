-- ============================================================================
-- SAP-1 : Registro generico de 8 bits con carga activa en bajo
--   Se usa para: Acumulador A (La'), Registro B (Lb'), Registro de salida (Lo')
--   load_n = '0' -> carga el bus W en el flanco positivo
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity register8 is
    port (
        clk    : in  std_logic;
        en_r   : in  std_logic;
        clr    : in  std_logic;
        load_n : in  std_logic;
        d      : in  std_logic_vector(7 downto 0);
        q      : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of register8 is
    signal r : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                r <= (others => '0');
            elsif en_r = '1' and load_n = '0' then
                r <= d;
            end if;
        end if;
    end process;
    q <= r;
end architecture;
