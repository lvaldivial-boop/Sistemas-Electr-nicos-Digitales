-- Contador de segundos del semaforo (contador del proyecto original).
-- Cuenta un paso por cada "tick" de 1 s. Cambios respecto al original:
--  * un solo reloj (50 MHz) con habilitador tick, en lugar de un reloj de 1 Hz;
--  * 5 bits directos (el original tenia 32 y usaba solo los 5 menores);
--  * limpieza sincrona.  La senal "enable" del original en realidad PONIA A CERO
--    el contador cuando valia '1'; aqui se llama "hold" para no confundir.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

entity contador is
    port (
        clk     : in  STD_LOGIC;                      -- 50 MHz
        tick    : in  STD_LOGIC;                      -- 1 pulso por segundo
        hold    : in  STD_LOGIC;                      -- '1' = mantener en 0 (pausa)
        clear   : in  STD_LOGIC;                      -- '1' = poner en 0
        counter : out STD_LOGIC_VECTOR(4 downto 0)
    );
end contador;

architecture Behavioral of contador is
    signal c : unsigned(4 downto 0) := (others => '0');
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if hold = '1' or clear = '1' then
                c <= (others => '0');
            elsif tick = '1' then
                c <= c + 1;
            end if;
        end if;
    end process;
    counter <= std_logic_vector(c);
end Behavioral;
