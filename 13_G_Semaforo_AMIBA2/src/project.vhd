-- Semaforo (nivel "project" del proyecto original, estructural).
-- Misma conexion que en Quartus: divisor -> contador -> maquina de estados.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use work.my_components.all;

entity project is
    generic ( DIVISOR : integer := 50000000 );
    port (
        clk_in, hold, reset : in  STD_LOGIC;
        red    : out STD_LOGIC_VECTOR(2 downto 0);
        yellow : out STD_LOGIC_VECTOR(2 downto 0);
        green  : out STD_LOGIC_VECTOR(2 downto 0)
    );
end project;

architecture structural of project is
    signal counter       : STD_LOGIC_VECTOR(4 downto 0);
    signal tick, clk_out : STD_LOGIC;
    signal reset_counter : STD_LOGIC;
begin
    U1: FrequencyDivider generic map (DIVISOR) port map (clk_in, reset, tick, clk_out);
    U2: contador port map (clk_in, tick, hold, reset_counter, counter);
    U3: SM2 port map (reset, clk_in, counter, red, yellow, green, reset_counter);
end structural;
