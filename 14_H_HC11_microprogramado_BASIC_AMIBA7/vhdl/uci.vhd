-- ==========================================================================
--  uci.vhd
--  Unidad de Control de Interrupciones (Sección 5.7 y B.3.1).
--  Dos flip-flops S-R guardan las peticiones de IRQ y XIRQ (activas en bajo,
--  se detecta el flanco de bajada).  El microprograma los limpia (campo UCI)
--  al entrar a la rutina de atención.  Entrega:
--     INT : hay una petición no enmascarada (I para IRQ, X para XIRQ)
--     Av  : dirección de microprograma de la rutina de atención
--           (XIRQ tiene prioridad sobre IRQ)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.microprograma_pkg.all;

entity uci is
  port (
    clk    : in  std_logic;
    ce     : in  std_logic;
    rst    : in  std_logic;
    irq_n  : in  std_logic;
    xirq_n : in  std_logic;
    borra  : in  std_logic_vector(1 downto 0);   -- campo UCI de la micropalabra
    mask_i : in  std_logic;                      -- bandera I del CCR
    mask_x : in  std_logic;                      -- bandera X del CCR
    int_o  : out std_logic;
    av     : out std_logic_vector(11 downto 0)
  );
end entity;

architecture rtl of uci is
  signal irq_s, xirq_s     : std_logic_vector(2 downto 0) := (others => '1');
  signal pend_i, pend_x    : std_logic := '0';
  signal act_i, act_x      : std_logic;
begin
  process (clk)
  begin
    if rising_edge(clk) then
      irq_s  <= irq_s(1 downto 0)  & irq_n;     -- sincronizadores
      xirq_s <= xirq_s(1 downto 0) & xirq_n;
      if rst = '1' then
        pend_i <= '0';
        pend_x <= '0';
      else
        if irq_s(2) = '1' and irq_s(1) = '0' then
          pend_i <= '1';
        elsif ce = '1' and borra(0) = '1' then
          pend_i <= '0';
        end if;
        if xirq_s(2) = '1' and xirq_s(1) = '0' then
          pend_x <= '1';
        elsif ce = '1' and borra(1) = '1' then
          pend_x <= '0';
        end if;
      end if;
    end if;
  end process;

  act_i <= pend_i and not mask_i;
  act_x <= pend_x and not mask_x;
  int_o <= act_i or act_x;
  av    <= AV_XIRQ when act_x = '1' else AV_IRQ;
end architecture;
