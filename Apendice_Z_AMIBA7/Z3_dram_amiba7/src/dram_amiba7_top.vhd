-- dram_amiba7_top.vhd  (Z.3, AMIBA 7)
-- La DRAM es el modelo dram_modelo dentro del FPGA, con retencion de 1 s.
-- sw(0) = SW8: '1' refresco encendido.  sw(1) = SW7: '0' muestra bytes
-- erroneos, '1' filas refrescadas.  sw(7) = SW1: '1' hexadecimal.
-- PB1: reinicio; al soltarlo se escribe la memoria, se esperan 3 s y se lee.
-- LED8 = led(0): termino.
-- LCD 16x2: refresco, fase de la prueba, bytes erroneos y filas refrescadas.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.lcd_texto_pkg.all;

entity dram_amiba7_top is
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
end entity dram_amiba7_top;

architecture rtl of dram_amiba7_top is
  signal rst, fin : std_logic;
  signal fase : std_logic_vector(1 downto 0);
  signal err  : unsigned(8 downto 0);
  signal nref, valor : unsigned(15 downto 0);
  signal d1, d2, d3, d4 : std_logic_vector(4 downto 0);
  signal puntos : std_logic_vector(3 downto 0);
  signal cero : std_logic;
  signal l1v, l2v : std_logic_vector(127 downto 0);
begin
  u_rst : entity work.boton_pulso
    port map (clk => clk_50, boton => pb(0), nivel => rst, pulso => open);

  u_prueba : entity work.prueba_dram
    generic map (T_RET  => 50_000_000,      -- 1 s de retencion
                 T_REF  => 2_000_000,       -- una fila cada 40 ms
                 ESPERA => 150_000_000)     -- 3 s sin accesos
    port map (clk => clk_50, rst => rst, ref_en => sw(0),
              errores => err, refrescos => nref, listo => fin, fase_out => fase);

  valor <= nref when sw(1) = '1' else resize(err, 16);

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

  -- LCD:  linea 1 "DRAM REFRESCO:SI"   linea 2 "ESPERA  E000 R00"
  process (clk_50)
    variable a, b : lcd_line_t;
  begin
    if rising_edge(clk_50) then
      if sw(0) = '1' then a := txt("DRAM REFRESCO:SI"); else a := txt("DRAM REFRESCO:NO"); end if;
      case fase is
        when "00"   => b := txt("ESCRIBE E    R  ");
        when "01"   => b := txt("ESPERA  E    R  ");
        when "10"   => b := txt("LEE     E    R  ");
        when others => b := txt("FIN     E    R  ");
      end case;
      pon_dec(b, 9, resize(err, 16), 3);
      pon_dec(b, 14, nref, 2);
      l1v <= pack_line(a);  l2v <= pack_line(b);
    end if;
  end process;
end architecture rtl;
