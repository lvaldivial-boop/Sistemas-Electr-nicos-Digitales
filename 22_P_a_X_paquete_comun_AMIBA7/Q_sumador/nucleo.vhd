-- nucleo.vhd (practica Q) : sumador/restador de 8 bits en complemento a 2,
-- armado como en la protoboard: dos registros de 8 bits (cuatro 74LS173),
-- dos 74LS283 en cascada y dos 74LS86 que invierten B cuando se resta.
--   A - B = A + (not B) + 1 : las XOR invierten B con SUB = 1 y SUB entra
--   tambien como acarreo inicial C0 del primer 74LS283.
-- Modos (aux los recorre; el digito izquierdo muestra el modo):
--   0  Cargar A: paso guarda sw en A.         hex(7..0) = A,  led = A
--   1  Cargar B: paso guarda sw en B.         hex(7..0) = B,  led = B
--   2  Suma  A + B                            hex(7..0) = S,  led = S
--   3  Resta A - B                            hex(7..0) = S,  led = S
--   En los modos 2 y 3, hex(11..8) = banderas C V N Z y alarma = V
--   (desbordamiento con signo).
--   En los modos 2 y 3, sw(0) = 1 sustituye los 74LS86 por 74LS32 (OR), el
--   chip que aparece en la propuesta original, para ver por que no sirve.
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
  signal modo  : unsigned(1 downto 0) := "00";
  signal aux_p : std_logic;
  signal ga_n, gb_n : std_logic;              -- habilitacion de carga de A y B
  signal ra, rb : std_logic_vector(7 downto 0);
  signal sub    : std_logic;
  signal sub4   : std_logic_vector(3 downto 0);
  signal bx_86, bx_32, bx : std_logic_vector(7 downto 0);
  signal s      : std_logic_vector(7 downto 0);
  signal c4_lo, c4_hi : std_logic;
  signal fc, fv, fn, fz : std_logic;
  signal clr    : std_logic;
begin
  u_fa : entity work.flanco port map (clk => clk, x => aux, p => aux_p);
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then modo <= "00";
      elsif aux_p = '1' then modo <= modo + 1;
      end if;
    end if;
  end process;

  clr  <= rst;
  ga_n <= '0' when modo = "00" else '1';
  gb_n <= '0' when modo = "01" else '1';

  -- Registro A: dos 74LS173 (bits 3..0 y 7..4); paso es su reloj
  ua_l : entity work.ttl74173
    port map (clk => clk, cp => paso, clr => clr, g1_n => ga_n, g2_n => '0',
              m => '0', n => '0', d => sw(3 downto 0), q => open,
              q_val => ra(3 downto 0), q_oe => open);
  ua_h : entity work.ttl74173
    port map (clk => clk, cp => paso, clr => clr, g1_n => ga_n, g2_n => '0',
              m => '0', n => '0', d => sw(7 downto 4), q => open,
              q_val => ra(7 downto 4), q_oe => open);
  -- Registro B
  ub_l : entity work.ttl74173
    port map (clk => clk, cp => paso, clr => clr, g1_n => gb_n, g2_n => '0',
              m => '0', n => '0', d => sw(3 downto 0), q => open,
              q_val => rb(3 downto 0), q_oe => open);
  ub_h : entity work.ttl74173
    port map (clk => clk, cp => paso, clr => clr, g1_n => gb_n, g2_n => '0',
              m => '0', n => '0', d => sw(7 downto 4), q => open,
              q_val => rb(7 downto 4), q_oe => open);

  -- SUB = 1 en el modo 3
  sub  <= '1' when modo = "11" else '0';
  sub4 <= (others => sub);

  -- Dos 74LS86: B xor SUB
  ux_l : entity work.ttl7486 port map (a => rb(3 downto 0), b => sub4, y => bx_86(3 downto 0));
  ux_h : entity work.ttl7486 port map (a => rb(7 downto 4), b => sub4, y => bx_86(7 downto 4));
  -- La version equivocada: dos 74LS32 (B or SUB)
  uo_l : entity work.ttl7432 port map (a => rb(3 downto 0), b => sub4, y => bx_32(3 downto 0));
  uo_h : entity work.ttl7432 port map (a => rb(7 downto 4), b => sub4, y => bx_32(7 downto 4));
  bx <= bx_32 when sw(0) = '1' and modo(1) = '1' else bx_86;

  -- Dos 74LS283 en cascada: C4 del primero entra como C0 del segundo
  us_l : entity work.ttl74283
    port map (a => ra(3 downto 0), b => bx(3 downto 0), c0 => sub,
              s => s(3 downto 0), c4 => c4_lo);
  us_h : entity work.ttl74283
    port map (a => ra(7 downto 4), b => bx(7 downto 4), c0 => c4_lo,
              s => s(7 downto 4), c4 => c4_hi);

  -- Banderas
  fc <= c4_hi;                                         -- acarreo (en la resta: 1 = no hubo prestamo)
  fv <= (ra(7) xnor bx(7)) and (s(7) xor ra(7));       -- desbordamiento con signo
  fn <= s(7);
  fz <= '1' when s = x"00" else '0';

  process(modo, ra, rb, s, fc, fv, fn, fz)
  begin
    hex <= "00" & std_logic_vector(modo) & x"000";
    alarma <= '0';
    case modo is
      when "00" =>
        hex(7 downto 0) <= ra; led <= ra;
      when "01" =>
        hex(7 downto 0) <= rb; led <= rb;
      when others =>
        hex(11 downto 0) <= fc & fv & fn & fz & s;
        led <= s;
        alarma <= fv;
    end case;
  end process;

  uart_tx <= '1';
  -- Texto para el LCD 16x2
  lcd1 <= pad16(txt("CARGAR A  SW=") & hexs(sw)) when modo = "00" else
          pad16(txt("CARGAR B  SW=") & hexs(sw)) when modo = "01" else
          pad16(hexs(ra) & txt("h+") & hexs(rb) & txt("h 74LS32")) when modo = "10" and sw(0) = '1' else
          pad16(hexs(ra) & txt("h+") & hexs(rb) & txt("h")) when modo = "10" else
          pad16(hexs(ra) & txt("h-") & hexs(rb) & txt("h 74LS32")) when sw(0) = '1' else
          pad16(hexs(ra) & txt("h-") & hexs(rb) & txt("h"));
  lcd2 <= pad16(txt("A=") & hexs(ra) & txt("h = ") & dec3(ra)) when modo = "00" else
          pad16(txt("B=") & hexs(rb) & txt("h = ") & dec3(rb)) when modo = "01" else
          pad16(hexs(s) & txt("h=") & dec3(s) & txt(" CVNZ") & bin(fc & fv & fn & fz));
end architecture;
