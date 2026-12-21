-- ============================================================================
-- Sincronizador: pasa senales de la CPU TTL (que corre con clk_sap) al
-- dominio de 50 MHz del panel, la LCD y PuTTY.
--   out_ld : pulso de 1 ciclo despues de cada flanco positivo con Lo' = 0
--            (se acaba de ejecutar OUT; el registro de salida ya cargo)
--   halted : HLT' invertido y sincronizado
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity ttl_sync is
    port (
        clk     : in  std_logic;
        clk_sap : in  std_logic;
        lo_n    : in  std_logic;
        hlt_n   : in  std_logic;
        out_ld  : out std_logic;
        halted  : out std_logic
    );
end entity;

architecture rtl of ttl_sync is
    signal c0, c1, c2 : std_logic := '0';
    signal l0, l1, l2 : std_logic := '1';
    signal h0, h1     : std_logic := '1';
    signal ev         : std_logic_vector(3 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            c0 <= clk_sap; c1 <= c0; c2 <= c1;
            l0 <= lo_n;    l1 <= l0; l2 <= l1;
            h0 <= hlt_n;   h1 <= h0;
            -- flanco positivo del reloj SAP con Lo' activo justo antes del flanco
            if c1 = '1' and c2 = '0' and l2 = '0' then
                ev <= ev(2 downto 0) & '1';
            else
                ev <= ev(2 downto 0) & '0';
            end if;
        end if;
    end process;
    out_ld <= ev(3);          -- unos ciclos despues, cuando OUT ya es estable
    halted <= not h1;
end architecture;
