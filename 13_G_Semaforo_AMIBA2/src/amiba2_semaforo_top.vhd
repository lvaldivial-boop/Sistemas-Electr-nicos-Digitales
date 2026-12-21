-- Semaforo en la Amiba 2 (Spartan 6, ISE 14.7). TOP MODULE.
-- Tres semaforos = LED RGB D1, D2 y D3. Colores:
--   rojo -> LED rojo   verde -> LED verde   amarillo -> LED AZUL
-- (con AMARILLO_MEZCLA = true el amarillo se hace con rojo + verde).
-- S1 (RUN): arriba = el semaforo corre; abajo = pausa en el estado inicial.
-- PB1: reinicio (todos apagados mientras se mantiene presionado).
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity amiba2_semaforo_top is
    generic ( DIVISOR : integer := 50000000;
              AMARILLO_MEZCLA : boolean := false );
    port (
        CLK50   : in  STD_LOGIC;                      -- E7
        BTN_RST : in  STD_LOGIC;                      -- PB1
        SW_RUN  : in  STD_LOGIC;                      -- S1
        LED_R   : out STD_LOGIC_VECTOR(0 to 7);       -- indice 0 = D1 ... 7 = D8
        LED_G   : out STD_LOGIC_VECTOR(0 to 7);
        LED_B   : out STD_LOGIC_VECTOR(0 to 7)
    );
end amiba2_semaforo_top;

architecture rtl of amiba2_semaforo_top is
    component project is
        generic ( DIVISOR : integer := 50000000 );
        port (
            clk_in, hold, reset : in  STD_LOGIC;
            red, yellow, green  : out STD_LOGIC_VECTOR(2 downto 0)
        );
    end component;
    signal rst_s, run_s : STD_LOGIC_VECTOR(1 downto 0) := "00";
    signal rst, hold    : STD_LOGIC;
    signal red, yellow, green : STD_LOGIC_VECTOR(2 downto 0);
begin
    -- sincronizar entradas asincronas
    process(CLK50)
    begin
        if rising_edge(CLK50) then
            rst_s <= rst_s(0) & BTN_RST;
            run_s <= run_s(0) & SW_RUN;
        end if;
    end process;
    rst  <= rst_s(1);
    hold <= not run_s(1);

    sem: project generic map (DIVISOR)
         port map (CLK50, hold, rst, red, yellow, green);

    g_azul: if not AMARILLO_MEZCLA generate
        LED_R <= red(0) & red(1) & red(2) & "00000";
        LED_G <= green(0) & green(1) & green(2) & "00000";
        LED_B <= yellow(0) & yellow(1) & yellow(2) & "00000";
    end generate;
    g_mezcla: if AMARILLO_MEZCLA generate
        LED_R <= (red(0) or yellow(0)) & (red(1) or yellow(1)) & (red(2) or yellow(2)) & "00000";
        LED_G <= (green(0) or yellow(0)) & (green(1) or yellow(1)) & (green(2) or yellow(2)) & "00000";
        LED_B <= "00000000";
    end generate;
end rtl;
