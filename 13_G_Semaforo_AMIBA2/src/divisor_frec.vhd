-- Divisor de frecuencia (FrequencyDivider del proyecto original de Quartus).
-- 50 MHz -> pulso "tick" de 1 clock cada segundo, y onda cuadrada de 1 Hz.
-- Cambio respecto al original: se agrega la salida TICK (habilitador) para que
-- todo el diseno use un solo reloj de 50 MHz (mas seguro en la Spartan 6).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity FrequencyDivider is
    generic ( DIVISOR : integer := 50000000 );  -- ciclos de reloj por segundo
    port (
        clk_in  : in  STD_LOGIC;   -- 50 MHz
        reset   : in  STD_LOGIC;   -- reinicio (activo en alto)
        tick    : out STD_LOGIC;   -- un pulso por segundo
        clk_out : out STD_LOGIC    -- onda cuadrada de 1 Hz
    );
end FrequencyDivider;

architecture Behavioral of FrequencyDivider is
    signal cuenta : integer range 0 to DIVISOR := 0;
    signal onda   : STD_LOGIC := '0';
    signal t      : STD_LOGIC := '0';
begin
    process(clk_in)
    begin
        if rising_edge(clk_in) then
            t <= '0';
            if reset = '1' then
                cuenta <= 0;
                onda   <= '0';
            elsif cuenta = DIVISOR - 1 then
                cuenta <= 0;
                t      <= '1';
            else
                cuenta <= cuenta + 1;
                if cuenta = DIVISOR / 2 - 1 then
                    onda <= '1';
                end if;
            end if;
            if cuenta = DIVISOR - 1 and reset = '0' then
                onda <= '0';
            end if;
        end if;
    end process;
    tick    <= t;
    clk_out <= onda;
end Behavioral;
