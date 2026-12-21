-- my_components.vhd : declaraciones de los componentes del semaforo
-- (compilar antes que project.vhd)
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

package my_components is
    component FrequencyDivider is
        generic ( DIVISOR : integer := 50000000 );
        port (
            clk_in  : in  STD_LOGIC;
            reset   : in  STD_LOGIC;
            tick    : out STD_LOGIC;
            clk_out : out STD_LOGIC
        );
    end component;

    component contador is
        port (
            clk     : in  STD_LOGIC;
            tick    : in  STD_LOGIC;
            hold    : in  STD_LOGIC;
            clear   : in  STD_LOGIC;
            counter : out STD_LOGIC_VECTOR(4 downto 0)
        );
    end component;

    component SM2 is
        port (
            reset         : in  STD_LOGIC := '0';
            clock         : in  STD_LOGIC;
            counter       : in  STD_LOGIC_VECTOR(4 downto 0) := "00000";
            red           : out STD_LOGIC_VECTOR(2 downto 0);
            yellow        : out STD_LOGIC_VECTOR(2 downto 0);
            green         : out STD_LOGIC_VECTOR(2 downto 0);
            reset_counter : out STD_LOGIC
        );
    end component;
end package my_components;
