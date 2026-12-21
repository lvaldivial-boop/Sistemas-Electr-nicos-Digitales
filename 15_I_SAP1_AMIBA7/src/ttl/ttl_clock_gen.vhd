-- ============================================================================
-- Reloj del SAP-1 TTL (equivale al 555 C28, a los debouncers C24/C26 y a los
-- flip-flops de arranque/paso C25/C29 de la Fig. 10-14).
--   Genera una senal de reloj REAL (clk_sap) para los chips 74xx:
--     auto = '1' : onda cuadrada de CPU_HZ (o FAST_HZ si fast = '1')
--     auto = '0' : un pulso alto de ~10 us por cada 'step'
--   Cuando HLT' = 0 el reloj se queda en bajo (como en el libro).
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity ttl_clock_gen is
    generic (
        CLK_HZ  : natural := 50_000_000;
        CPU_HZ  : natural := 2;
        FAST_HZ : natural := 1000
    );
    port (
        clk     : in  std_logic;
        run     : in  std_logic;
        auto    : in  std_logic;
        fast    : in  std_logic;
        step    : in  std_logic;
        hlt_n   : in  std_logic;
        clk_sap : out std_logic
    );
end entity;

architecture rtl of ttl_clock_gen is
    constant HALF   : natural := CLK_HZ / (2 * CPU_HZ);
    constant HALF_F : natural := CLK_HZ / (2 * FAST_HZ);
    constant PULSE  : natural := CLK_HZ / 100_000;          -- 10 us
    signal cnt  : natural range 0 to HALF := 0;
    signal lvl  : std_logic := '0';
    signal h0, h1 : std_logic := '1';
begin
    process (clk)
    begin
        if rising_edge(clk) then
            h0 <= hlt_n;                 -- sincronizar HLT' (viene de la logica TTL)
            h1 <= h0;
            if run = '0' then
                cnt <= 0;
                lvl <= '0';
            elsif auto = '1' then
                if (fast = '0' and cnt >= HALF - 1) or (fast = '1' and cnt >= HALF_F - 1) then
                    cnt <= 0;
                    if lvl = '1' then
                        lvl <= '0';      -- siempre se completa el ciclo
                    elsif h1 = '1' then
                        lvl <= '1';      -- con HLT' = 0 ya no vuelve a subir
                    end if;
                else
                    cnt <= cnt + 1;
                end if;
            else
                if lvl = '1' then
                    if cnt >= PULSE then
                        cnt <= 0;
                        lvl <= '0';
                    else
                        cnt <= cnt + 1;
                    end if;
                elsif step = '1' and h1 = '1' then
                    cnt <= 0;
                    lvl <= '1';
                end if;
            end if;
        end if;
    end process;
    clk_sap <= lvl;
end architecture;
