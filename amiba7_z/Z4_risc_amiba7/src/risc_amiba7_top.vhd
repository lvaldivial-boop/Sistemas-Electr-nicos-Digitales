-- risc_amiba7_top.vhd  (Z.4, AMIBA 7)
-- PB1 = pb(0): reinicio.  sw(5) = SW3: '1' paso a paso, una instruccion cada
-- vez que se oprime PB2 = pb(1); '0' corre a 50 MHz.
-- Display: sw(4) = SW4 '1' ciclos ejecutados; si no, sw(3) = SW5 '1' M[20];
-- si no, el registro r(sw(2..0)).  sw(7) = SW1: '1' hexadecimal.
-- led(7..0) = contador de programa (pc).  Punto del digito derecho = HALT.
-- LCD 16x2: pc, instruccion, M[20] y ciclos; HALT se marca con H.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.lcd_texto_pkg.all;

entity risc_amiba7_top is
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
end entity risc_amiba7_top;

architecture rtl of risc_amiba7_top is
  signal rst, paso, en, halt : std_logic;
  signal r_sel, res, pc : std_logic_vector(7 downto 0);
  signal ir : std_logic_vector(15 downto 0);
  signal cyc, valor : unsigned(15 downto 0);
  signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
  signal puntos : std_logic_vector(3 downto 0);
  signal cero : std_logic;
  signal l1v, l2v : std_logic_vector(127 downto 0);
begin
  u_rst : entity work.boton_pulso
    port map (clk => clk_50, boton => pb(0), nivel => rst, pulso => open);
  u_paso : entity work.boton_pulso
    port map (clk => clk_50, boton => pb(1), nivel => open, pulso => paso);

  en <= paso when sw(5) = '1' else '1';

  u_cpu : entity work.risc8
    port map (clk => clk_50, rst => rst, en => en, sel_reg => sw(2 downto 0),
              reg_out => r_sel, resul => res, pc_out => pc, ir_out => ir, ciclos => cyc, halt => halt);

  valor <= cyc when sw(4) = '1' else
           resize(unsigned(res), 16) when sw(3) = '1' else
           resize(unsigned(r_sel), 16);

  u_val : entity work.valor7seg
    port map (valor => valor, hex => sw(7), d1 => d1, d2 => d2, d3 => d3, d4 => d4);
  u_dsp : entity work.display7seg
    port map (clk => clk_50, d1 => d1, d2 => d2, d3 => d3, d4 => d4, dp => puntos,
              seg => seg, dot => dot, anode => an);

  puntos <= "000" & halt;
  led <= pc;
  u_lcd : entity work.lcd_hd44780
    port map (clk => clk_50, rst => cero, line1 => l1v, line2 => l2v,
              lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);
  cero <= '0';                 -- la LCD no se reinicia con PB1

  -- LCD:  linea 1 "PC:009 IR:6440 H"   linea 2 "M20:074 CIC:0028"
  process (clk_50)
    variable a, b : lcd_line_t;
  begin
    if rising_edge(clk_50) then
      a := txt("PC:    IR:      ");
      pon_dec(a, 3, resize(unsigned(pc), 16), 3);
      pon_hex(a, 10, unsigned(ir), 4);
      if halt = '1' then pon_txt(a, 15, "H"); end if;
      b := txt("M20:    CIC:    ");
      pon_dec(b, 4, resize(unsigned(res), 16), 3);
      pon_dec(b, 12, cyc, 4);
      l1v <= pack_line(a);  l2v <= pack_line(b);
    end if;
  end process;
end architecture rtl;
