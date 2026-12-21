-- ==========================================================================
--  cpu_hc11.vhd
--  Microprocesador de 8 bits tipo 68HC11 ("module_wire" del Apéndice B):
--  camino de datos + unidad de control (UCC) + unidad de interrupciones (UCI).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.microprograma_pkg.all;

entity cpu_hc11 is
  port (
    clk      : in  std_logic;
    ce       : in  std_logic;                      -- habilitación de reloj
    rst      : in  std_logic;                      -- reset síncrono, activo alto
    irq_n    : in  std_logic;
    xirq_n   : in  std_logic;
    -- bus externo
    dir      : out std_logic_vector(15 downto 0);
    dir_sig  : out std_logic_vector(15 downto 0);  -- dirección del próximo ciclo
    dato_ent : in  std_logic_vector(7 downto 0);
    dato_sal : out std_logic_vector(7 downto 0);
    as_o     : out std_logic;                      -- acceso a memoria
    esc_o    : out std_logic;                      -- 1 = escritura
    -- depuración
    pc_o     : out std_logic_vector(15 downto 0);
    a_o, b_o : out std_logic_vector(7 downto 0);
    x_o, y_o, sp_o : out std_logic_vector(15 downto 0);
    ccr_o    : out std_logic_vector(7 downto 0);
    ir_o     : out std_logic_vector(7 downto 0);
    up_o     : out std_logic_vector(11 downto 0);  -- dirección de microprograma
    fin_instr: out std_logic                       -- '1' en el estado fetch1
  );
end entity;

architecture estructural of cpu_hc11 is
  signal c        : t_control;
  signal bus_bajo : std_logic_vector(7 downto 0);
  signal ccr      : std_logic_vector(7 downto 0);
  signal d7, qo, fc : std_logic;
  signal int_s    : std_logic;
  signal av       : std_logic_vector(11 downto 0);
  signal p        : std_logic_vector(11 downto 0);
begin
  u_ucc : entity work.ucc
    port map (clk => clk, ce => ce, rst => rst, bus_bajo => bus_bajo, ccr => ccr,
              d7 => d7, qo => qo, fc => fc, int_i => int_s, av => av,
              ctrl => c, p_o => p, ir_o => ir_o);

  u_cd : entity work.camino_datos
    port map (clk => clk, ce => ce, c => c,
              dir => dir, dir_sig => dir_sig, dato_ent => dato_ent, dato_sal => dato_sal,
              bus_bajo => bus_bajo, ccr => ccr, d7 => d7, qo => qo, fc => fc,
              a_o => a_o, b_o => b_o, x_o => x_o, y_o => y_o, sp_o => sp_o, pc_o => pc_o);

  u_uci : entity work.uci
    port map (clk => clk, ce => ce, rst => rst, irq_n => irq_n, xirq_n => xirq_n,
              borra => c.m_uci, mask_i => ccr(4), mask_x => ccr(6),
              int_o => int_s, av => av);

  as_o      <= c.m_as;
  esc_o     <= c.m_esc;
  ccr_o     <= ccr;
  up_o      <= p;
  fin_instr <= '1' when p = UP_FETCH1 else '0';
end architecture;
