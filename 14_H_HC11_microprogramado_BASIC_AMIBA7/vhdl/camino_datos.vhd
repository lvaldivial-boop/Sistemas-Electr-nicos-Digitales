-- ==========================================================================
--  camino_datos.vhd
--  Camino de datos (módulo "arquitectura_wire" del Apéndice B, Figura 6.1):
--  acumuladores A y B, registros contadores X, Y, SP, PC y RA, registro de
--  direcciones, registro de estados, UPA, bus de datos interno (16 bits),
--  bus de direcciones interno (16 bits) y buffer de datos (parte alta/baja).
--
--  Los buses de tres estados del libro se implantan con multiplexores
--  (campo FTE para el bus de datos y FDIR para el de direcciones).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.microprograma_pkg.all;

entity camino_datos is
  port (
    clk      : in  std_logic;
    ce       : in  std_logic;
    c        : in  t_control;
    -- interfaz con la memoria externa
    dir      : out std_logic_vector(15 downto 0);  -- registro de direcciones
    dir_sig  : out std_logic_vector(15 downto 0);  -- su valor siguiente
    dato_ent : in  std_logic_vector(7 downto 0);
    dato_sal : out std_logic_vector(7 downto 0);
    -- hacia la unidad de control
    bus_bajo : out std_logic_vector(7 downto 0);
    ccr      : out std_logic_vector(7 downto 0);
    d7, qo, fc : out std_logic;
    -- registros visibles (depuración)
    a_o, b_o : out std_logic_vector(7 downto 0);
    x_o, y_o, sp_o, pc_o : out std_logic_vector(15 downto 0)
  );
end entity;

architecture estructural of camino_datos is
  signal bdi, bai          : std_logic_vector(15 downto 0);   -- buses internos
  signal a, b              : std_logic_vector(7 downto 0);
  signal x, y, sp, pc, ra  : std_logic_vector(15 downto 0);
  signal ccr_i             : std_logic_vector(7 downto 0);
  signal y_upa, q_upa      : std_logic_vector(7 downto 0);
  signal h_u, n_u, z_u, v_u, c_u : std_logic;
  signal ar                : std_logic_vector(15 downto 0);
begin
  -- ---------------------------------------------- bus de datos interno
  process (c, a, b, x, y, sp, pc, ra, dato_ent, y_upa, q_upa, ccr_i)
  begin
    case to_integer(unsigned(c.m_fte)) is
      when FTE_A      => bdi <= x"00" & a;
      when FTE_B      => bdi <= x"00" & b;
      when FTE_D      => bdi <= a & b;
      when FTE_X      => bdi <= x;
      when FTE_Y      => bdi <= y;
      when FTE_SP     => bdi <= sp;
      when FTE_PC     => bdi <= pc;
      when FTE_RA     => bdi <= ra;
      when FTE_MEM    =>                          -- buffer de datos
        if c.m_bd = '1' then
          bdi <= dato_ent & x"00";                -- parte alta
        else
          bdi <= x"00" & dato_ent;                -- parte baja
        end if;
      when FTE_UPA_L  => bdi <= x"00" & y_upa;
      when FTE_UPA_H  => bdi <= y_upa & x"00";
      when FTE_CCR    => bdi <= x"00" & ccr_i;
      when FTE_UPA_Q  => bdi <= x"00" & q_upa;
      when FTE_MEM_SX =>                          -- con extensión de signo
        bdi(15 downto 8) <= (others => dato_ent(7));
        bdi(7 downto 0)  <= dato_ent;
      when others     => bdi <= (others => '0');
    end case;
  end process;

  -- ---------------------------------------------- bus de direcciones interno
  process (c, pc, x, y, sp, ra)
  begin
    case to_integer(unsigned(c.m_fdir)) is
      when FDIR_PC  => bai <= pc;
      when FDIR_X   => bai <= x;
      when FDIR_Y   => bai <= y;
      when FDIR_SP  => bai <= sp;
      when FDIR_RA  => bai <= ra;
      when FDIR_VEC => bai <= x"FFF" & c.m_vec;    -- vectores $FFFx
      when others   => bai <= (others => '0');
    end case;
  end process;

  -- buffer de datos hacia la memoria: parte alta o baja del bus
  dato_sal <= bdi(15 downto 8) when c.m_bd = '1' else bdi(7 downto 0);

  -- ---------------------------------------------- registros
  u_acca : entity work.acumulador
    port map (clk => clk, ce => ce, ctrl => c.m_ca, bus_in => bdi, q => a, n => open, z => open);
  u_accb : entity work.acumulador
    port map (clk => clk, ce => ce, ctrl => c.m_cb, bus_in => bdi, q => b, n => open, z => open);

  u_pc : entity work.registro_contador16
    port map (clk => clk, ce => ce, ctrl => c.m_cpc, bus_in => bdi, bus_dir => bai,
              q => pc, n => open, z => open);
  u_sp : entity work.registro_contador16
    port map (clk => clk, ce => ce, ctrl => c.m_csp, bus_in => bdi, bus_dir => bai,
              q => sp, n => open, z => open);
  u_ix : entity work.registro_contador16
    port map (clk => clk, ce => ce, ctrl => c.m_cx, bus_in => bdi, bus_dir => bai,
              q => x, n => open, z => open);
  u_iy : entity work.registro_contador16
    port map (clk => clk, ce => ce, ctrl => c.m_cy, bus_in => bdi, bus_dir => bai,
              q => y, n => open, z => open);
  u_ra : entity work.registro_contador16
    generic map (CON_SUMA => true)
    port map (clk => clk, ce => ce, ctrl => c.m_cra, bus_in => bdi, bus_dir => bai,
              q => ra, n => open, z => open);

  u_rd : entity work.registro_direcciones
    port map (clk => clk, ce => ce, cbd => c.m_cbd, bus_dir => bai, q => ar, sig => dir_sig);

  -- ---------------------------------------------- UPA y registro de estados
  u_upa : entity work.upa
    port map (clk => clk, ce => ce, usel => c.m_usel, uop => c.m_uop,
              selmux => c.m_selmux, hab => c.m_hab, uq => c.m_uq, ucnt => c.m_ucnt,
              a => a, b => b, d => bdi(7 downto 0), dh => bdi(15 downto 8), c_ccr => ccr_i(0),
              y => y_upa, q => q_upa,
              h_o => h_u, n_o => n_u, z_o => z_u, v_o => v_u, c_o => c_u,
              d7 => d7, qo => qo, fc => fc);

  u_ccr : entity work.registro_estados
    port map (clk => clk, ce => ce,
              fc => c.m_fc, fv => c.m_fv, fz => c.m_fz, fn => c.m_fn,
              fh => c.m_fh, fi => c.m_fi, fx => c.m_fx, fs => c.m_fs,
              h_upa => h_u, n_upa => n_u, z_upa => z_u, v_upa => v_u, c_upa => c_u,
              bus_in => bdi, ccr => ccr_i);

  dir      <= ar;
  bus_bajo <= bdi(7 downto 0);
  ccr      <= ccr_i;
  a_o <= a;  b_o <= b;  x_o <= x;  y_o <= y;  sp_o <= sp;  pc_o <= pc;
end architecture;
