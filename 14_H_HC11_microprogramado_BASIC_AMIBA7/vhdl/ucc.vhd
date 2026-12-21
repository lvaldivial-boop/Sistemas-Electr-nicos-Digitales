-- ==========================================================================
--  ucc.vhd
--  Unidad de Control de la Computadora (Sección 5.2 y B.3.2):
--  registro de instrucción + secuenciador + lógica de selección + memoria de
--  microprograma.  Entrega las líneas de control decodificadas.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.microprograma_pkg.all;

entity ucc is
  port (
    clk      : in  std_logic;
    ce       : in  std_logic;
    rst      : in  std_logic;
    bus_bajo : in  std_logic_vector(7 downto 0);   -- del camino de datos
    ccr      : in  std_logic_vector(7 downto 0);
    d7, qo, fc : in std_logic;
    int_i    : in  std_logic;                      -- de la UCI
    av       : in  std_logic_vector(11 downto 0);
    ctrl     : out t_control;                      -- líneas de control
    p_o      : out std_logic_vector(11 downto 0);  -- estado presente
    ir_o     : out std_logic_vector(7 downto 0)
  );
end entity;

architecture estructural of ucc is
  signal uw      : t_uw;
  signal c       : t_control;
  signal am      : std_logic_vector(11 downto 0);
  signal cc      : std_logic;
  signal sig     : std_logic_vector(11 downto 0);
  signal en_rom  : std_logic;
begin
  c <= decodifica(uw);

  u_ir : entity work.registro_instruccion
    port map (clk => clk, ce => ce, rst => rst, bus_bajo => bus_bajo,
              instr => c.m_instr, pag2_set => c.m_pag2,
              am => am, ir => ir_o, pag2 => open);

  u_sel : entity work.logica_seleccion
    port map (prueba => c.m_prueba, vf => c.m_vf, ccr => ccr, int_i => int_i,
              d7 => d7, qo => qo, fc => fc, cc => cc);

  u_sec : entity work.secuenciador
    port map (clk => clk, ce => ce, rst => rst, instr => c.m_instr, cc => cc,
              ap => c.m_liga, am => am, av => av, p => p_o, sig => sig);

  en_rom <= ce or rst;

  u_rom : entity work.memoria_microprograma
    port map (clk => clk, en => en_rom, dir => sig, uw => uw);

  ctrl <= c;
end architecture;
