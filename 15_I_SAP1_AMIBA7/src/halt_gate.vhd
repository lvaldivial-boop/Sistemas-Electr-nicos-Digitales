-- ============================================================================
-- SAP-1 : Compuerta de reloj por HLT y aviso de OUT
--   en_r_g = en_r AND NOT halt     (HLT detiene el reloj)
--   out_ld = en_r_g AND NOT Lo'    (pulso cuando se ejecuta OUT)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity halt_gate is
    port (
        en_r   : in  std_logic;
        halt   : in  std_logic;
        lo_n   : in  std_logic;
        en_r_g : out std_logic;
        out_ld : out std_logic
    );
end entity;

architecture rtl of halt_gate is
    signal g : std_logic;
begin
    g      <= en_r and not halt;
    en_r_g <= g;
    out_ld <= g and not lo_n;
end architecture;
