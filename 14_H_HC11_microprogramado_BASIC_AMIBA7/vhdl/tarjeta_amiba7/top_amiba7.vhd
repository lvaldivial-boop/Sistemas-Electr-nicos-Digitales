-- ==========================================================================
--  top_amiba7.vhd
--  Nivel superior para la tarjeta AMIBA 7 de INTESC
--  (Spartan-7 XC7S25-CSGA225-1, oscilador de 50 MHz en M9, Vivado).
--  Según el "Manual de AMIBA 7 Rev B" (sep-2026).
--
--  Joystick (pull-down, '1' al accionar):
--     PB5  centro    (J12)  reset de la computadora
--     PB1  arriba    (K13)  IRQ
--     PB3  abajo     (K15)  XIRQ
--     PB2  izquierda (K14)  modo: RÁPIDO -> LENTO -> PASO
--     PB4  derecha   (J15)  ejecuta una instrucción (modo PASO)
--  (El botón RESET de la tarjeta reconfigura el FPGA desde la FLASH.)
--
--  SW1..SW8   -> PORTC ($1003) bits 0..7     ('1' = switch arriba)
--  LED1..LED8 <- PORTA ($1000) bits 0..7     (activos en alto)
--  Display (4 dígitos):
--     modo RÁPIDO        : DISPH ($1005) : DISPB ($1004)
--     modos LENTO y PASO : PC (dirección de la siguiente instrucción)
--     punto de DP4 = PASO, punto de DP3 = LENTO
--  Matriz 5x5, fila 1: banderas  H N Z V C  (columnas 1..5) del CCR
--  LCD 2x16 en el puerto P5 (RS H11, RW H12, E G11, D0..D7): periférico
--  $1010 (comando / estado) y $1011 (dato) de la computadora.
--  Puerto serie (SCI $102B-$102F) por el canal B del FT2232 -> PuTTY,
--  9600 8N1: RXD del FPGA en R11 (TXD del FTDI), TXD del FPGA en N11.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_amiba7 is
  generic (
    DIV_RAPIDO : integer := 2;          -- 25 M microciclos/s
    DIV_LENTO  : integer := 5000000;    -- 10 microciclos/s
    BAUD       : integer := 9600
  );
  port (
    clk_50mhz : in  std_logic;
    joy       : in  std_logic_vector(5 downto 1);  -- PB1..PB5 del joystick
    sw        : in  std_logic_vector(7 downto 0);
    led       : out std_logic_vector(7 downto 0);
    seg       : out std_logic_vector(7 downto 0);  -- pd g f e d c b a (activos en bajo)
    an        : out std_logic_vector(3 downto 0);  -- an(3)=DP1 izq. ... an(0)=DP4
    mat_fila  : out std_logic_vector(5 downto 1);  -- matriz LED, activas en bajo
    mat_col   : out std_logic_vector(5 downto 1);
    lcd_rs    : out std_logic;                     -- LCD 2x16, puerto P5
    lcd_rw    : out std_logic;
    lcd_e     : out std_logic;
    lcd_d     : out std_logic_vector(7 downto 0);
    uart_rx   : in  std_logic;                     -- desde la PC (FTDI TXD)
    uart_tx   : out std_logic                      -- hacia la PC (FTDI RXD)
  );
end entity;

architecture estructural of top_amiba7 is
  signal clk          : std_logic;
  signal rst          : std_logic;
  signal rst_por      : unsigned(3 downto 0) := (others => '0');
  signal b_rst, b_irq, b_xirq : std_logic;
  signal p_modo, p_paso       : std_logic;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal ce           : std_logic;
  signal modo         : std_logic_vector(1 downto 0);
  signal fin_instr    : std_logic;
  signal leds_i, dispb, disph, ccr : std_logic_vector(7 downto 0);
  signal pc           : std_logic_vector(15 downto 0);
  signal valor        : std_logic_vector(15 downto 0);
  signal puntos       : std_logic_vector(3 downto 0);
  signal irq_n, xirq_n : std_logic;
  signal banderas     : std_logic_vector(5 downto 1);
begin
  clk <= clk_50mhz;

  -- reset al encender + centro del joystick
  process (clk)
  begin
    if rising_edge(clk) then
      if rst_por /= "1111" then
        rst_por <= rst_por + 1;
      end if;
      sw_s1 <= sw;
      sw_s2 <= sw_s1;
    end if;
  end process;
  rst <= '1' when rst_por /= "1111" or b_rst = '1' else '0';

  u_ab5 : entity work.antirrebote port map (clk => clk, boton => joy(5), nivel => b_rst,  pulso => open);
  u_ab1 : entity work.antirrebote port map (clk => clk, boton => joy(1), nivel => b_irq,  pulso => open);
  u_ab3 : entity work.antirrebote port map (clk => clk, boton => joy(3), nivel => b_xirq, pulso => open);
  u_ab2 : entity work.antirrebote port map (clk => clk, boton => joy(2), nivel => open,   pulso => p_modo);
  u_ab4 : entity work.antirrebote port map (clk => clk, boton => joy(4), nivel => open,   pulso => p_paso);

  irq_n  <= not b_irq;
  xirq_n <= not b_xirq;

  u_reloj : entity work.control_reloj
    generic map (DIV_RAPIDO => DIV_RAPIDO, DIV_LENTO => DIV_LENTO)
    port map (clk => clk, rst => rst, modo_btn => p_modo, paso_btn => p_paso,
              fin_instr => fin_instr, ce => ce, modo => modo);

  u_comp : entity work.computadora
    generic map (CLK_HZ => 50000000, BAUD => BAUD)
    port map (clk => clk, ce => ce, rst => rst, irq_n => irq_n, xirq_n => xirq_n,
              switches => sw_s2, leds => leds_i, dispb => dispb, disph => disph,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d,
              rxd => uart_rx, txd => uart_tx,
              pc_o => pc, a_o => open, b_o => open, ccr_o => ccr, up_o => open,
              fin_instr => fin_instr);

  valor  <= disph & dispb when modo = "00" else pc;
  puntos <= "00" & modo(0) & modo(1);       -- DP3 = LENTO, DP4 = PASO

  u_disp : entity work.display4x7seg
    port map (clk => clk, valor => valor, puntos => puntos, seg => seg, an => an);

  led <= leds_i;

  -- matriz LED: sólo la fila 1 encendida; columnas = H N Z V C (activas en bajo)
  mat_fila <= "11110";                      -- fila 1 activa (bit 1)
  banderas(1) <= ccr(5);                    -- H
  banderas(2) <= ccr(3);                    -- N
  banderas(3) <= ccr(2);                    -- Z
  banderas(4) <= ccr(1);                    -- V
  banderas(5) <= ccr(0);                    -- C
  mat_col  <= not banderas;
end architecture;
