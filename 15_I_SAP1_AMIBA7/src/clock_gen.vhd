-- ============================================================================
-- Generador del reloj SAP-1 (como el bloque de reloj del libro)
--   auto = '1' : reloj libre de CPU_HZ Hz
--   auto = '0' : paso a paso, un ciclo completo por cada pulso "step"
--   run  = '0' : reloj detenido (modo programacion)
-- Salidas: en_r (flanco positivo) y en_f (flanco negativo), pulsos de 1 ciclo
-- de 50 MHz. Tambien se entrega el nivel del reloj para un LED/indicador.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity clock_gen is
    generic (
        CLK_HZ : natural := 50_000_000;
        CPU_HZ : natural := 2;
        FAST_HZ: natural := 1000
    );
    port (
        clk     : in  std_logic;
        run     : in  std_logic;
        auto    : in  std_logic;
        fast    : in  std_logic;           -- '1' usa FAST_HZ en modo automatico
        step    : in  std_logic;
        en_r    : out std_logic;
        en_f    : out std_logic;
        clk_lvl : out std_logic
    );
end entity;

architecture rtl of clock_gen is
    constant HALF   : natural := CLK_HZ / (2 * CPU_HZ);
    constant HALF_F : natural := CLK_HZ / (2 * FAST_HZ);
    signal cnt    : natural range 0 to HALF := 0;
    signal lvl    : std_logic := '0';
    signal step_d : std_logic := '0';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            en_r   <= '0';
            en_f   <= '0';
            step_d <= '0';
            if run = '0' then
                cnt <= 0;
                lvl <= '0';
            elsif auto = '1' then
                if (fast = '0' and cnt >= HALF - 1) or (fast = '1' and cnt >= HALF_F - 1) then
                    cnt <= 0;
                    lvl <= not lvl;
                    if lvl = '0' then
                        en_r <= '1';     -- 0 -> 1
                    else
                        en_f <= '1';     -- 1 -> 0
                    end if;
                else
                    cnt <= cnt + 1;
                end if;
            else
                -- paso a paso: flanco positivo y, un ciclo despues, el negativo
                if step = '1' then
                    en_r   <= '1';
                    step_d <= '1';
                elsif step_d = '1' then
                    en_f <= '1';
                end if;
                lvl <= '0';
            end if;
        end if;
    end process;
    clk_lvl <= lvl;
end architecture;
