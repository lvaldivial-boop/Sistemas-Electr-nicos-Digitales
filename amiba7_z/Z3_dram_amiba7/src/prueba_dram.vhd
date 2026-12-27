-- prueba_dram.vhd  (Z.3)
-- Prueba de retencion: escribe las 256 direcciones con (a mod 128)*2 + 1,
-- espera ESPERA ciclos sin acceder y lee todo, contando los bytes erroneos.
-- El bit 0 del patron siempre es 1, asi que una fila perdida (0x00) nunca
-- coincide por casualidad.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity prueba_dram is
  generic (
    T_RET  : positive := 2000;
    T_REF  : positive := 100;
    ESPERA : natural  := 5000
  );
  port (
    clk        : in  std_logic;
    rst        : in  std_logic;
    ref_en     : in  std_logic;
    errores    : out unsigned(8 downto 0);
    refrescos  : out unsigned(15 downto 0);
    listo      : out std_logic;
    fase_out   : out std_logic_vector(1 downto 0)   -- 00 escribe, 01 espera, 10 lee, 11 fin
  );
end entity prueba_dram;

architecture rtl of prueba_dram is
  type fase_t is (F_ESCRIBE, F_ESPERA, F_LEE, F_FIN);
  signal fase  : fase_t := F_ESCRIBE;
  signal a     : unsigned(8 downto 0) := (others => '0');
  signal t     : natural range 0 to ESPERA := 0;
  signal req, we, ack, refr : std_logic;
  signal rdata, wdata : std_logic_vector(7 downto 0);
  signal d_addr : std_logic_vector(3 downto 0);
  signal ras_n, cas_n, we_n : std_logic;
  signal d_din, d_dout : std_logic_vector(7 downto 0);
  signal n_err : unsigned(8 downto 0) := (others => '0');
  signal n_ref : unsigned(15 downto 0) := (others => '0');

  function patron(x : unsigned(8 downto 0)) return std_logic_vector is
  begin
    return std_logic_vector(x(6 downto 0)) & '1';
  end function;
begin
  req   <= '1' when fase = F_ESCRIBE or fase = F_LEE else '0';
  we    <= '1' when fase = F_ESCRIBE else '0';
  wdata <= patron(a);

  u_ctl : entity work.controlador_dram
    generic map (T_REF => T_REF)
    port map (clk => clk, rst => rst, ref_en => ref_en, req => req, we => we,
              addr => std_logic_vector(a(7 downto 0)), wdata => wdata,
              rdata => rdata, ack => ack, refresco => refr,
              d_addr => d_addr, ras_n => ras_n, cas_n => cas_n, we_n => we_n,
              d_din => d_din, d_dout => d_dout);

  u_dram : entity work.dram_modelo
    generic map (T_RET => T_RET)
    port map (clk => clk, addr => d_addr, ras_n => ras_n, cas_n => cas_n,
              we_n => we_n, din => d_din, dout => d_dout);

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        fase <= F_ESCRIBE; a <= (others => '0'); t <= 0;
        n_err <= (others => '0'); n_ref <= (others => '0');
      else
        if refr = '1' and fase /= F_FIN then n_ref <= n_ref + 1; end if;   -- se congela al terminar
        case fase is
          when F_ESCRIBE =>
            if ack = '1' then
              if a = 255 then a <= (others => '0'); fase <= F_ESPERA;
              else a <= a + 1; end if;
            end if;
          when F_ESPERA =>
            if t = ESPERA then fase <= F_LEE; else t <= t + 1; end if;
          when F_LEE =>
            if ack = '1' then
              if rdata /= patron(a) then n_err <= n_err + 1; end if;
              if a = 255 then fase <= F_FIN; else a <= a + 1; end if;
            end if;
          when F_FIN =>
            null;
        end case;
      end if;
    end if;
  end process;

  errores   <= n_err;
  refrescos <= n_ref;
  listo     <= '1' when fase = F_FIN else '0';
  with fase select
    fase_out <= "00" when F_ESCRIBE, "01" when F_ESPERA, "10" when F_LEE, "11" when others;
end architecture rtl;
