-- vm_amiba7_top.vhd  (Z.2, AMIBA 7)
-- PB1 = pb(0): reinicio; al soltarlo corre el patron de sw(1..0).
-- sw(3..2): 00 aciertos de TLB   01 fallos de TLB   10 fallos de pagina   11 ciclos
-- sw(7) = SW1: '1' hexadecimal. Los ciclos del patron 01 (10 368) pasan de
-- 9999: en decimal se ve "----" y hay que leerlos en hexadecimal (2880).
-- LED8 = led(0): termino.
-- LCD 16x2: todos los resultados a la vez.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.lcd_texto_pkg.all;

entity vm_amiba7_top is
  port (
    clk_50 : in  std_logic;
    sw     : in  std_logic_vector(7 downto 0);
    pb     : in  std_logic_vector(4 downto 0);
    led    : out std_logic_vector(7 downto 0);
    seg    : out std_logic_vector(6 downto 0);
    dot    : out std_logic;
    an     : out std_logic_vector(3 downto 0);
    lcd_rs : out std_logic;
    lcd_rw : out std_logic;
    lcd_e  : out std_logic;
    lcd_d  : out std_logic_vector(7 downto 0)
  );
end entity vm_amiba7_top;

architecture rtl of vm_amiba7_top is
  signal rst, fin : std_logic;
  signal th, tm, pf, cyc, valor : unsigned(15 downto 0);
  signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
  signal puntos : std_logic_vector(3 downto 0);
  signal cero : std_logic;
  signal l1v, l2v : std_logic_vector(127 downto 0);
begin
  u_rst : entity work.boton_pulso
    port map (clk => clk_50, boton => pb(0), nivel => rst, pulso => open);

  u_sis : entity work.sistema_vm
    generic map (LAT => 40)
    port map (clk => clk_50, rst => rst, patron => sw(1 downto 0),
              n_tlb_hit => th, n_tlb_mis => tm, n_pf => pf, n_ciclos => cyc,
              listo => fin, dbg_ack => open, dbg_vaddr => open, dbg_data => open);

  with sw(3 downto 2) select
    valor <= th when "00", tm when "01", pf when "10", cyc when others;

  u_val : entity work.valor7seg
    port map (valor => valor, hex => sw(7), d1 => d1, d2 => d2, d3 => d3, d4 => d4);
  u_dsp : entity work.display7seg
    port map (clk => clk_50, d1 => d1, d2 => d2, d3 => d3, d4 => d4, dp => puntos,
              seg => seg, dot => dot, anode => an);

  puntos <= "0000";
  led <= "0000000" & fin;
  u_lcd : entity work.lcd_hd44780
    port map (clk => clk_50, rst => cero, line1 => l1v, line2 => l2v,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);
  cero <= '0';                 -- la LCD no se reinicia con PB1

  -- LCD:  linea 1 "MV P0 CIC:10368 "   linea 2 "TA252 TF004 FP04"
  process (clk_50)
    variable a, b : lcd_line_t;
  begin
    if rising_edge(clk_50) then
      a := txt("MV P  CIC:      ");
      pon_dec(a, 4, resize(unsigned(sw(1 downto 0)), 16), 1);
      pon_dec(a, 10, cyc, 5);
      b := txt("TA    TF    FP  ");
      pon_dec(b, 2, th, 3);  pon_dec(b, 8, tm, 3);  pon_dec(b, 14, pf, 2);
      l1v <= pack_line(a);  l2v <= pack_line(b);
    end if;
  end process;
end architecture rtl;
