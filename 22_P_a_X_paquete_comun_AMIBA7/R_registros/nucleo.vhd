-- nucleo.vhd (practica R) : registros de 8 bits con 74LS173, bus de datos
-- comun con 74LS245 y microoperaciones de transferencia controladas por reloj.
--
-- Bloques (como en la computadora de 8 bits de protoboard):
--   Registro A  : dos 74LS173, entra y sale del bus.
--   Registro B  : dos 74LS173, entra y sale del bus.
--   Sumador     : dos 74LS283 y dos 74LS86 (practica Q) con A y B; un
--                 74LS245 pone el resultado en el bus (EO).
--   Entrada     : un 74LS245 pone los switches en el bus (SWO).
--   Salida OUT  : dos 74LS173 que solo leen del bus; se ven en los LED.
--   Secuenciador: un 74LS161 cuenta los pasos T0..T7 y una ROM de 8 palabras
--                 entrega la palabra de control de cada paso.
--   Reloj       : boton paso (manual) o un 555 astable emulado de 0.72 Hz
--                 (automatico). aux cambia entre manual y automatico.
--
-- Palabra de control (bit = 1 activa la senal):
--   7 SU  6 EO  5 SWO  4 OI  3 BO  2 BI  1 AO  0 AI
--
-- Indicadores: hex(15..12) = paso T, hex(11) = automatico, hex(10) = bus
-- flotando, hex(7..0) = valor del bus; led = registro OUT;
-- alarma = dos o mas salidas en el bus al mismo tiempo (conflicto).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lcd_texto_pkg.all;
use work.bus_pkg.all;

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
  -- Microprograma: editalo para probar otras transferencias
  type rom_t is array (0 to 7) of std_logic_vector(7 downto 0);
  constant MICRO : rom_t := (
    0 => "00100001",   -- T0: SWO, AI      A   <- SW
    1 => "00000110",   -- T1: AO, BI       B   <- A
    2 => "00100001",   -- T2: SWO, AI      A   <- SW (cambia los switches antes)
    3 => "01000001",   -- T3: EO, AI       A   <- A + B
    4 => "00010010",   -- T4: AO, OI       OUT <- A
    5 => "11000100",   -- T5: SU, EO, BI   B   <- A - B
    6 => "00011000",   -- T6: BO, OI       OUT <- B
    7 => "00001010"    -- T7: AO, BO       conflicto a proposito: no carga nada
  );

  signal aux_p   : std_logic;
  signal auto    : std_logic := '0';
  signal reloj   : std_logic;
  signal r555    : std_logic;
  signal hlt_n   : std_logic;
  signal mux_a, mux_b, mux_y : std_logic_vector(3 downto 0);
  signal t       : std_logic_vector(3 downto 0);
  signal cw      : std_logic_vector(7 downto 0);
  signal ai_n, ao_n, bi_n, bo_n, oi_n, swo_n, eo_n : std_logic;
  signal ra, rb, ro, rbus : std_logic_vector(7 downto 0);
  signal a_oe, b_oe, sw_oe, e_oe : std_logic;
  signal a_oe_h, b_oe_h : std_logic;
  signal sub4    : std_logic_vector(3 downto 0);
  signal bx, suma : std_logic_vector(7 downto 0);
  signal c4_lo   : std_logic;
  signal fuentes : slv8_array(0 to 3);
  signal oes     : std_logic_vector(3 downto 0);
  signal flot, conf : std_logic;
  signal clr_n, uno : std_logic;
  signal sw_b, e_b : std_logic_vector(7 downto 0);
  constant R1 : unsigned(19 downto 0) := to_unsigned(1_000, 20);     -- 1 k
  constant R2 : unsigned(19 downto 0) := to_unsigned(100_000, 20);   -- 100 k
begin
  -- aux alterna manual / automatico
  u_fa : entity work.flanco port map (clk => clk, x => aux, p => aux_p);
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then auto <= '0';
      elsif aux_p = '1' then auto <= not auto;
      end if;
    end if;
  end process;

  -- 555 astable: 1 k, 100 k, 10 uF -> 1.44 / (201 k * 10 uF) = 0.72 Hz
  hlt_n <= auto;                          -- en manual el 555 queda detenido
  u555 : entity work.ne555_astable
    generic map (CLK_HZ => CLK_HZ, C_NF => 10_000)
    port map (clk => clk, reset_n => hlt_n, r1 => R1, r2 => R2, q => r555);

  -- 74LS157: elige el reloj (A = boton, B = 555)
  mux_a <= "000" & paso;
  mux_b <= "000" & r555;
  um : entity work.ttl74157
    port map (a => mux_a, b => mux_b, sel => auto, g_n => '0', y => mux_y);
  reloj <= mux_y(0);

  -- Secuenciador: 74LS161 (se usan Q2..Q0) y ROM de microprograma
  clr_n <= not rst;
  uno   <= '1';
  uc : entity work.ttl74161
    port map (clk => clk, cp => reloj, clr_n => clr_n, load_n => uno,
              enp => uno, ent => uno, d => "0000", q => t, rco => open);
  cw <= MICRO(to_integer(unsigned(t(2 downto 0))));

  ai_n  <= not cw(0);
  ao_n  <= not cw(1);
  bi_n  <= not cw(2);
  bo_n  <= not cw(3);
  oi_n  <= not cw(4);
  swo_n <= not cw(5);
  eo_n  <= not cw(6);
  sub4  <= (others => cw(7));

  -- Registro A (74LS173 x 2). M = N = AO' : salida al bus solo con AO = 1
  ua_l : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => ai_n, g2_n => '0',
              m => ao_n, n => ao_n, d => rbus(3 downto 0), q => open,
              q_val => ra(3 downto 0), q_oe => a_oe);
  ua_h : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => ai_n, g2_n => '0',
              m => ao_n, n => ao_n, d => rbus(7 downto 4), q => open,
              q_val => ra(7 downto 4), q_oe => a_oe_h);
  -- Registro B
  ub_l : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => bi_n, g2_n => '0',
              m => bo_n, n => bo_n, d => rbus(3 downto 0), q => open,
              q_val => rb(3 downto 0), q_oe => b_oe);
  ub_h : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => bi_n, g2_n => '0',
              m => bo_n, n => bo_n, d => rbus(7 downto 4), q => open,
              q_val => rb(7 downto 4), q_oe => b_oe_h);
  -- Registro de salida OUT (nunca escribe en el bus: M = N = 1)
  uo_l : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => oi_n, g2_n => '0',
              m => uno, n => uno, d => rbus(3 downto 0), q => open,
              q_val => ro(3 downto 0), q_oe => open);
  uo_h : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => oi_n, g2_n => '0',
              m => uno, n => uno, d => rbus(7 downto 4), q => open,
              q_val => ro(7 downto 4), q_oe => open);

  -- Sumador/restador (practica Q)
  ux_l : entity work.ttl7486 port map (a => rb(3 downto 0), b => sub4, y => bx(3 downto 0));
  ux_h : entity work.ttl7486 port map (a => rb(7 downto 4), b => sub4, y => bx(7 downto 4));
  us_l : entity work.ttl74283
    port map (a => ra(3 downto 0), b => bx(3 downto 0), c0 => cw(7),
              s => suma(3 downto 0), c4 => c4_lo);
  us_h : entity work.ttl74283
    port map (a => ra(7 downto 4), b => bx(7 downto 4), c0 => c4_lo,
              s => suma(7 downto 4), c4 => open);

  -- 74LS245 de los switches y del sumador (A -> B, OE' = SWO' o EO')
  u_sw : entity work.ttl74245
    port map (a_in => sw, b_in => rbus, dir => uno, oe_n => swo_n,
              a_out => open, b_out => open, a_oe => open, b_oe => sw_oe);
  u_e  : entity work.ttl74245
    port map (a_in => suma, b_in => rbus, dir => uno, oe_n => eo_n,
              a_out => open, b_out => open, a_oe => open, b_oe => e_oe);
  sw_b <= sw;
  e_b  <= suma;

  -- Bus: el multiplexor que sustituye a las salidas de tres estados
  fuentes(0) <= ra;   oes(0) <= a_oe;
  fuentes(1) <= rb;   oes(1) <= b_oe;
  fuentes(2) <= sw_b; oes(2) <= sw_oe;
  fuentes(3) <= e_b;  oes(3) <= e_oe;
  ubus : entity work.bus_8
    generic map (N => 4)
    port map (val => fuentes, oe => oes, bus_out => rbus,
              flotando => flot, conflicto => conf);

  led    <= ro;
  hex    <= t & auto & flot & "00" & rbus;
  alarma <= conf;
  uart_tx <= '1';
  -- Texto para el LCD 16x2
  lcd1 <= pad16(txt("T") & hexs(t) & txt(" CW=") & bin(cw) & txt(" A")) when auto = '1' else
          pad16(txt("T") & hexs(t) & txt(" CW=") & bin(cw) & txt(" M"));
  lcd2 <= pad16(txt("BUS=") & hexs(rbus) & txt(" CONFLICTO")) when conf = '1' else
          pad16(txt("BUS=") & hexs(rbus) & txt(" A") & hexs(ra) & txt(" B") & hexs(rb));
end architecture;
