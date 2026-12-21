-- nucleo.vhd (practica S) : modulo de reloj con tres temporizadores 555
-- emulados (astable, monoestable y biestable) y la logica de seleccion,
-- como el modulo de reloj de la computadora de 8 bits de protoboard.
--
--   U1 555 astable   R1 = 1 k, R2 = 1 k + sw * 3.9 k (el "potenciometro"),
--                    C = 1 uF  ->  f = 1.44 / ((R1 + 2 R2) C), de 480 Hz a 0.72 Hz
--   U2 555 monoest.  R = 1 M, C = 0.1 uF -> pulso de 110 ms por cada vez que se
--                    presiona paso (elimina el rebote)
--   U3 555 biestable aux alterna entre AUTO (astable) y MANUAL (monoestable)
--   Logica (74LS04, 74LS08, 74LS32):
--        CLK = ((U1 and not SEL) or (U2 and SEL)) and not HLT
--   HLT se deja en 0; en la practica de registros seria una senal de control.
--
-- Indicadores:
--   hex   = periodo de CLK en milisegundos, en decimal (AUTO), o numero de
--           pulsos dados con paso, en decimal (MANUAL)
--   led   = contador de 8 bits (dos 74LS161 en cascada) que cuenta CLK
--   alarma (punto decimal o LED rojo) = la propia senal CLK
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lcd_texto_pkg.all;

entity nucleo is
  generic (CLK_HZ : natural := 50_000_000);
  port (clk     : in  std_logic;
        rst     : in  std_logic;
        sw      : in  std_logic_vector(7 downto 0);
        paso    : in  std_logic;
        aux     : in  std_logic;
        uart_rx : in  std_logic;
        uart_tx : out std_logic;
        led     : out std_logic_vector(7 downto 0);
        hex     : out std_logic_vector(15 downto 0);
        alarma  : out std_logic;
        lcd1    : out std_logic_vector(127 downto 0);   -- texto del LCD 16x2, linea 1
        lcd2    : out std_logic_vector(127 downto 0));  -- linea 2
end entity;

architecture rtl of nucleo is
  constant R1   : unsigned(19 downto 0) := to_unsigned(1_000, 20);
  constant RMON : unsigned(19 downto 0) := to_unsigned(1_000_000, 20);
  signal r2      : unsigned(19 downto 0);
  signal uno, rst_n : std_logic;
  signal u1_q, u2_q, sel : std_logic;
  signal trig_mono : std_logic;
  signal aux_p     : std_logic;
  signal trig_bi, thr_bi : std_logic := '1';
  signal hlt     : std_logic;
  signal inv_a, inv_y : std_logic_vector(5 downto 0);
  signal and_a, and_b, and_y : std_logic_vector(3 downto 0);
  signal or_a, or_b, or_y    : std_logic_vector(3 downto 0);
  signal clk_out : std_logic;
  signal q_lo, q_hi : std_logic_vector(3 downto 0);
  signal rco_lo  : std_logic;
  -- medicion
  constant TICK_MS : natural := CLK_HZ / 1000;
  signal pre      : natural range 0 to TICK_MS := 0;
  signal ms_bcd   : unsigned(15 downto 0) := (others => '0');
  signal per_bcd  : std_logic_vector(15 downto 0) := (others => '0');
  signal pul_bcd  : unsigned(15 downto 0) := (others => '0');
  signal clk_ant  : std_logic := '0';

  -- suma 1 a un numero BCD de 4 digitos (satura en 9999)
  function bcd_inc(x : unsigned(15 downto 0)) return unsigned is
    variable r : unsigned(15 downto 0) := x;
  begin
    if x = x"9999" then return x; end if;
    for i in 0 to 3 loop
      if r(4*i+3 downto 4*i) = 9 then
        r(4*i+3 downto 4*i) := "0000";
      else
        r(4*i+3 downto 4*i) := r(4*i+3 downto 4*i) + 1;
        exit;
      end if;
    end loop;
    return r;
  end function;
begin
  uno   <= '1';
  rst_n <= not rst;

  -- U1: astable. R2 = 1 k + sw * 3.9 k
  r2 <= to_unsigned(1_000, 20) + resize(unsigned(sw) * to_unsigned(3_900, 12), 20);
  u1 : entity work.ne555_astable
    generic map (CLK_HZ => CLK_HZ, C_NF => 1_000)
    port map (clk => clk, reset_n => rst_n, r1 => R1, r2 => r2, q => u1_q);

  -- U2: monoestable disparado por el boton paso (trig activo en bajo)
  trig_mono <= not paso;
  u2 : entity work.ne555_mono
    generic map (CLK_HZ => CLK_HZ, C_NF => 100)
    port map (clk => clk, reset_n => rst_n, trig_n => trig_mono, r => RMON, q => u2_q);

  -- U3: biestable. aux genera un pulso en TRIG (pasar a MANUAL) o en THR
  -- (volver a AUTO), como el interruptor de dos posiciones del modulo real.
  u_fa : entity work.flanco port map (clk => clk, x => aux, p => aux_p);
  process(clk)
  begin
    if rising_edge(clk) then
      trig_bi <= '1'; thr_bi <= '0';
      if aux_p = '1' then
        if sel = '0' then trig_bi <= '0'; else thr_bi <= '1'; end if;
      end if;
    end if;
  end process;
  u3 : entity work.ne555_biestable
    port map (clk => clk, reset_n => rst_n, trig_n => trig_bi, thr => thr_bi, q => sel);

  -- Logica de seleccion con 74LS04, 74LS08 y 74LS32
  --   7404: g1 = not SEL, g2 = not HLT
  --   7408: g1 = U1 and not SEL, g2 = U2 and SEL, g3 = (g1 or g2) and not HLT
  --   7432: g1 = 7408.g1 or 7408.g2
  hlt   <= '0';
  inv_a <= "0000" & hlt & sel;
  ui : entity work.ttl7404 port map (a => inv_a, y => inv_y);
  and_a <= '0' & or_y(0)   & u2_q & u1_q;
  and_b <= '0' & inv_y(1)  & sel  & inv_y(0);
  ua : entity work.ttl7408 port map (a => and_a, b => and_b, y => and_y);
  or_a  <= "000" & and_y(0);
  or_b  <= "000" & and_y(1);
  uo : entity work.ttl7432 port map (a => or_a, b => or_b, y => or_y);
  clk_out <= and_y(2);

  -- Contador de 8 bits con dos 74LS161 en cascada (RCO -> ENT)
  uc_lo : entity work.ttl74161
    port map (clk => clk, cp => clk_out, clr_n => rst_n, load_n => uno,
              enp => uno, ent => uno, d => "0000", q => q_lo, rco => rco_lo);
  uc_hi : entity work.ttl74161
    port map (clk => clk, cp => clk_out, clr_n => rst_n, load_n => uno,
              enp => uno, ent => rco_lo, d => "0000", q => q_hi, rco => open);

  -- Medicion del periodo en ms (AUTO) y cuenta de pulsos (MANUAL), en BCD
  process(clk)
  begin
    if rising_edge(clk) then
      clk_ant <= clk_out;
      if rst = '1' then
        ms_bcd <= (others => '0'); per_bcd <= (others => '0');
        pul_bcd <= (others => '0'); pre <= 0;
      else
        if pre = TICK_MS - 1 then
          pre <= 0;
          ms_bcd <= bcd_inc(ms_bcd);
        else
          pre <= pre + 1;
        end if;
        if clk_out = '1' and clk_ant = '0' then        -- flanco de subida de CLK
          per_bcd <= std_logic_vector(ms_bcd);
          ms_bcd  <= (others => '0');
          pre     <= 0;
          if sel = '1' then pul_bcd <= bcd_inc(pul_bcd); end if;
        end if;
        if aux_p = '1' then pul_bcd <= (others => '0'); end if;
      end if;
    end if;
  end process;

  hex    <= std_logic_vector(pul_bcd) when sel = '1' else per_bcd;
  led    <= q_hi & q_lo;
  alarma <= clk_out;
  uart_tx <= '1';
  -- Texto para el LCD 16x2
  lcd1 <= pad16(txt("MANUAL MONOEST.")) when sel = '1' else
          pad16(txt("AUTO SW=") & dec3(sw));
  lcd2 <= pad16(txt("PULSOS=") & hexs(std_logic_vector(pul_bcd)) & txt(" C=") & hexs(q_hi & q_lo)) when sel = '1' else
          pad16(txt("T=") & hexs(per_bcd) & txt(" ms C=") & hexs(q_hi & q_lo));
end architecture;
