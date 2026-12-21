-- Maquina de estados del semaforo (SM2 del proyecto original, 3 semaforos).
-- Los bits (0), (1), (2) de red/yellow/green son los semaforos 0, 1 y 2.
-- Tiempos (en segundos del contador):
--   estado1: S2 verde, S0 y S1 rojo           hasta cuenta 4
--   estado2: S2 amarillo                      hasta 6
--   estado3: S1 verde, S0 y S2 rojo           hasta 11
--   estado4: S1 amarillo                      hasta 13
--   estado5: S0 verde, S1 y S2 rojo           hasta 18
--   estado6: S0 amarillo                      hasta 20, y vuelve al estado1
-- Cambios: registro de estado con reset sincrono, salidas decodificadas del
-- estado (no pueden quedar en 'X'), y reset_counter registrado.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity SM2 is
    port (
        reset         : in  STD_LOGIC := '0';
        clock         : in  STD_LOGIC;
        counter       : in  STD_LOGIC_VECTOR(4 downto 0) := "00000";
        red           : out STD_LOGIC_VECTOR(2 downto 0);
        yellow        : out STD_LOGIC_VECTOR(2 downto 0);
        green         : out STD_LOGIC_VECTOR(2 downto 0);
        reset_counter : out STD_LOGIC
    );
end SM2;

architecture BEHAVIOR of SM2 is
    type type_fstate is (state1, state2, state3, state4, state5, state6);
    signal fstate : type_fstate := state1;
begin
    -- registro de estado
    process(clock)
    begin
        if rising_edge(clock) then
            if reset = '1' then
                fstate <= state1;
            else
                case fstate is
                    when state1 => if counter = "00100" then fstate <= state2; end if;
                    when state2 => if counter = "00110" then fstate <= state3; end if;
                    when state3 => if counter = "01011" then fstate <= state4; end if;
                    when state4 => if counter = "01101" then fstate <= state5; end if;
                    when state5 => if counter = "10010" then fstate <= state6; end if;
                    when state6 => if counter = "10100" then fstate <= state1; end if;
                end case;
            end if;
        end if;
    end process;

    -- salidas (Moore); con reset todo apagado, como el original
    process(fstate, reset, counter)
    begin
        red    <= "000";
        yellow <= "000";
        green  <= "000";
        reset_counter <= '0';
        if reset = '0' then
            case fstate is
                when state1 =>
                    red <= "011";  green <= "100";
                    if counter = "10100" then reset_counter <= '1'; end if;
                when state2 =>
                    red <= "011";  yellow <= "100";
                when state3 =>
                    red <= "101";  green <= "010";
                when state4 =>
                    red <= "101";  yellow <= "010";
                when state5 =>
                    red <= "110";  green <= "001";
                when state6 =>
                    red <= "110";  yellow <= "001";
            end case;
        end if;
    end process;
end BEHAVIOR;
