-- ==========================================================================
--  top_amiba2.vhd
--  Nivel superior para la tarjeta Amiba 2 de INTESC (Spartan-6 XC6SLX9,
--  reloj de 50 MHz).  Conexiones (ver amiba2.ucf):
--     PB1  reset              PB4  cambia modo: RÁPIDO -> LENTO -> PASO
--     PB2  IRQ                PB5  ejecuta una instrucción (modo PASO)
--     PB3  XIRQ
--     S1..S8  -> PORTC ($1003) bits 0..7
--     D1..D8  <- PORTA ($1000) bits 0..7 (color verde de los LEDs RGB)
--     Display: 4 dígitos izq. = PC (dirección de la siguiente instrucción)
--              4 dígitos der. = DISPH ($1005) : DISPB ($1004)
--              punto del dígito 0 = modo PASO, punto del dígito 1 = modo LENTO
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_amiba2 is
  generic (
    DIV_RAPIDO      : integer := 2;
    DIV_LENTO       : integer := 5000000;
    LED_ACTIVO_BAJO : boolean := false;
    SEG_ACTIVO_BAJO : boolean := true;
    AN_ACTIVO_BAJO  : boolean := true
  );
  port (
    clk_50mhz : in  std_logic;
    pb        : in  std_logic_vector(5 downto 1);   -- botones, activos en alto
    sw        : in  std_logic_vector(7 downto 0);
    led       : out std_logic_vector(7 downto 0);
    seg       : out std_logic_vector(7 downto 0);   -- dp g f e d c b a
    an        : out std_logic_vector(7 downto 0)    -- an(7) = dígito izquierdo
  );
end entity;

architecture estructural of top_amiba2 is
  signal clk          : std_logic;
  signal rst          : std_logic;
  signal rst_por      : unsigned(3 downto 0) := (others => '0');
  signal b_rst, b_irq, b_xirq : std_logic;
  signal p_modo, p_paso       : std_logic;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal ce           : std_logic;
  signal modo         : std_logic_vector(1 downto 0);
  signal fin_instr    : std_logic;
  signal leds_i, dispb, disph : std_logic_vector(7 downto 0);
  signal pc           : std_logic_vector(15 downto 0);
  signal valor        : std_logic_vector(31 downto 0);
  signal puntos       : std_logic_vector(7 downto 0);
  signal irq_n, xirq_n : std_logic;
begin
  clk <= clk_50mhz;

  -- reset al encender + botón PB1
  process (clk)
  begin
    if rising_edge(clk) then
      if rst_por /= "1111" then
        rst_por <= rst_por + 1;
      end if;
      sw_s1 <= sw;               -- sincroniza los switches
      sw_s2 <= sw_s1;
    end if;
  end process;
  rst <= '1' when rst_por /= "1111" or b_rst = '1' else '0';

  u_ab1 : entity work.antirrebote port map (clk => clk, boton => pb(1), nivel => b_rst,  pulso => open);
  u_ab2 : entity work.antirrebote port map (clk => clk, boton => pb(2), nivel => b_irq,  pulso => open);
  u_ab3 : entity work.antirrebote port map (clk => clk, boton => pb(3), nivel => b_xirq, pulso => open);
  u_ab4 : entity work.antirrebote port map (clk => clk, boton => pb(4), nivel => open,   pulso => p_modo);
  u_ab5 : entity work.antirrebote port map (clk => clk, boton => pb(5), nivel => open,   pulso => p_paso);

  irq_n  <= not b_irq;
  xirq_n <= not b_xirq;

  u_reloj : entity work.control_reloj
    generic map (DIV_RAPIDO => DIV_RAPIDO, DIV_LENTO => DIV_LENTO)
    port map (clk => clk, rst => rst, modo_btn => p_modo, paso_btn => p_paso,
              fin_instr => fin_instr, ce => ce, modo => modo);

  u_comp : entity work.computadora
    port map (clk => clk, ce => ce, rst => rst, irq_n => irq_n, xirq_n => xirq_n,
              switches => sw_s2, leds => leds_i, dispb => dispb, disph => disph,
              pc_o => pc, a_o => open, b_o => open, ccr_o => open, up_o => open,
              fin_instr => fin_instr);

  valor  <= pc & disph & dispb;
  puntos <= "000000" & (modo(0)) & (modo(1));

  u_disp : entity work.display7seg
    generic map (SEG_ACTIVO_BAJO => SEG_ACTIVO_BAJO, AN_ACTIVO_BAJO => AN_ACTIVO_BAJO)
    port map (clk => clk, valor => valor, puntos => puntos, seg => seg, an => an);

  led <= not leds_i when LED_ACTIVO_BAJO else leds_i;
end architecture;
