-- nucleo.vhd (practica P) : logica combinacional y secuencial con los modelos
-- de los chips 74LS. 'aux' cambia de modo (se ve en el digito izquierdo):
--   Modo 0  Compuertas: sumador completo hecho SOLO con NAND (tres 7400) y
--           funciones AND, OR y NOT hechas SOLO con NOR (un 7402). Se compara
--           con el sumador hecho con 7486 + 7408 + 7432.
--             sw(0) = A, sw(1) = B, sw(2) = Cin
--             led(0) = S (NAND)  led(1) = Cout (NAND)
--             led(2) = S (7486)  led(3) = Cout (7408/7432)
--             led(4) = A AND B (NOR)  led(5) = A OR B (NOR)  led(6) = NOT A (NOR)
--             alarma = las dos versiones del sumador no coinciden (no debe pasar)
--   Modo 1  Latches: SR con dos NOR y S'R' con dos NAND, con 20 ns de retardo
--           por compuerta (cada salida pasa por un flip-flop del FPGA).
--             sw(0) = S, sw(1) = R (latch NOR, activos en alto)
--             sw(2) = S', sw(3) = R' (latch NAND, activos en bajo)
--             led(0) = Q, led(1) = Q' (NOR)   led(2) = Q, led(3) = Q' (NAND)
--             alarma = Q y Q' iguales en alguno de los dos latches
--   Modo 2  Contadores: contador asincrono de 4 bits con dos 74LS76 (J = K = 1)
--           y contador sincrono 74LS161, ambos con el mismo reloj. Un 74LS157
--           elige el reloj: sw(7) = 0 -> boton paso; sw(7) = 1 -> 2 Hz.
--             hex(7..4) = contador asincrono, hex(3..0) = 74LS161
--             led(3..0) = contador asincrono, led(7) = RCO del 74LS161
--   Modo 3  ASM: detector de la secuencia 1-0-1-1. Cada pulsacion de paso
--           introduce el bit sw(0). Maquina de Moore de 5 estados.
--             hex(3..0) = estado, led(3..0) = ultimos 4 bits, alarma = detectado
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
  signal modo   : unsigned(1 downto 0) := "00";
  signal aux_p, paso_p : std_logic;

  -- Modo 0 ------------------------------------------------------------
  signal a, b, ci : std_logic;
  signal n1a, n1b, n1y, n2a, n2b, n2y, n3a, n3b, n3y : std_logic_vector(3 downto 0);
  signal s_nand, c_nand : std_logic;
  signal x_a, x_b, x_y, and_y, or_y, o_a, o_b : std_logic_vector(3 downto 0);
  signal s_ref, c_ref : std_logic;
  signal nor_a, nor_b, nor_y : std_logic_vector(3 downto 0);
  signal led0 : std_logic_vector(7 downto 0);

  -- Modo 1 ------------------------------------------------------------
  signal q_nor   : std_logic := '0';
  signal qn_nor  : std_logic := '1';
  signal q_nand  : std_logic := '1';
  signal qn_nand : std_logic := '0';
  signal led1 : std_logic_vector(7 downto 0);

  -- Modo 2 ------------------------------------------------------------
  constant DIV2HZ : natural := CLK_HZ / 4;          -- cambia cada 250 ms -> 2 Hz
  signal div_cnt : natural range 0 to DIV2HZ := 0;
  signal reloj2  : std_logic := '0';
  signal mux_a, mux_b, mux_y : std_logic_vector(3 downto 0);
  signal cp_cont : std_logic;
  signal clr_n   : std_logic;
  signal ffa_q, ffb_q, cp_a, cp_b, clr_2 : std_logic_vector(1 downto 0);
  signal cnt_asin : std_logic_vector(3 downto 0);
  signal cnt_sinc : std_logic_vector(3 downto 0);
  signal rco      : std_logic;

  -- Modo 3 ------------------------------------------------------------
  type est_t is (E0, E1, E10, E101, E1011);
  signal est : est_t := E0;
  signal hist : std_logic_vector(3 downto 0) := "0000";
  signal est_num : std_logic_vector(3 downto 0);
begin
  u_fa : entity work.flanco port map (clk => clk, x => aux,  p => aux_p);
  u_fp : entity work.flanco port map (clk => clk, x => paso, p => paso_p);

  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then modo <= "00";
      elsif aux_p = '1' then modo <= modo + 1;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------
  -- Modo 0: sumador completo con 9 NAND (tres 7400)
  --   n1 = A nand B;  n2 = A nand n1;  n3 = B nand n1;  x = n2 nand n3 (A xor B)
  --   n5 = x nand Ci; n6 = x nand n5;  n7 = Ci nand n5; S = n6 nand n7
  --   Cout = n1 nand n5
  ---------------------------------------------------------------------
  a <= sw(0); b <= sw(1); ci <= sw(2);

  -- U1: g1 = A nand B (n1), g2 = A nand n1, g3 = B nand n1, g4 = g2 nand g3 (A xor B)
  n1a <= n1y(1) & b & a & a;
  n1b <= n1y(2) & n1y(0) & n1y(0) & b;
  u1 : entity work.ttl7400 port map (a => n1a, b => n1b, y => n1y);
  -- U2: g5 = X nand Ci (n5), g6 = X nand n5, g7 = Ci nand n5, g8 = g6 nand g7 (S)
  n2a <= n2y(1) & ci & n1y(3) & n1y(3);
  n2b <= n2y(2) & n2y(0) & n2y(0) & ci;
  u2 : entity work.ttl7400 port map (a => n2a, b => n2b, y => n2y);
  -- U3: g9 = n1 nand n5 (Cout); las otras tres compuertas sin usar (entradas en 1)
  n3a <= "111" & n1y(0);
  n3b <= "111" & n2y(0);
  u3 : entity work.ttl7400 port map (a => n3a, b => n3b, y => n3y);

  s_nand <= n2y(3);
  c_nand <= n3y(0);

  -- Referencia con 7486 (XOR), 7408 (AND) y 7432 (OR)
  x_a  <= "00" & x_y(0) & a;
  x_b  <= "00" & ci     & b;
  ux : entity work.ttl7486 port map (a => x_a, b => x_b, y => x_y);
  ua : entity work.ttl7408 port map (a => x_a, b => x_b, y => and_y);
  o_a  <= "000" & and_y(0);
  o_b  <= "000" & and_y(1);
  uo : entity work.ttl7432 port map (a => o_a, b => o_b, y => or_y);
  s_ref <= x_y(1);
  c_ref <= or_y(0);

  -- Funciones con solo NOR (7402):
  --   g1: NOT A = A nor A;  g2: NOT B = B nor B
  --   g3: A AND B = (NOT A) nor (NOT B);  g4: A nor B
  --   A OR B = NOT g4 (en la protoboard seria una quinta NOR, de otro 7402)
  nor_a <= a & nor_y(0) & b & a;
  nor_b <= b & nor_y(1) & b & a;
  un : entity work.ttl7402 port map (a => nor_a, b => nor_b, y => nor_y);

  led0 <= '0' & nor_y(0) & (not nor_y(3)) & nor_y(2) & c_ref & s_ref & c_nand & s_nand;

  ---------------------------------------------------------------------
  -- Modo 1: latches con retardo de una compuerta (20 ns)
  ---------------------------------------------------------------------
  process(clk)
  begin
    if rising_edge(clk) then
      q_nor   <= sw(1) nor qn_nor;     -- Q  = R nor Q'
      qn_nor  <= sw(0) nor q_nor;      -- Q' = S nor Q
      q_nand  <= sw(2) nand qn_nand;   -- Q  = S' nand Q'
      qn_nand <= sw(3) nand q_nand;    -- Q' = R' nand Q
    end if;
  end process;
  led1 <= "0000" & qn_nand & q_nand & qn_nor & q_nor;

  ---------------------------------------------------------------------
  -- Modo 2: contadores con 74LS157, 74LS76 y 74LS161
  ---------------------------------------------------------------------
  process(clk)
  begin
    if rising_edge(clk) then
      if div_cnt = DIV2HZ - 1 then
        div_cnt <= 0; reloj2 <= not reloj2;
      else
        div_cnt <= div_cnt + 1;
      end if;
    end if;
  end process;

  mux_a <= "000" & paso;              -- entrada A: boton
  mux_b <= "000" & reloj2;            -- entrada B: 2 Hz
  um : entity work.ttl74157 port map (a => mux_a, b => mux_b, sel => sw(7),
                                      g_n => '0', y => mux_y);
  cp_cont <= mux_y(0);
  clr_n   <= not rst;

  -- Contador asincrono: cada J-K cambia en el flanco de bajada del anterior.
  -- El primer flip-flop recibe el reloj invertido para que cuente en la
  -- subida, al mismo tiempo que el 74LS161.
  cp_a  <= ffa_q(0) & (not cp_cont);  -- FF1: reloj invertido; FF2: Q1
  cp_b  <= ffb_q(0) & ffa_q(1);        -- FF3: Q2; FF4: Q3
  clr_2 <= clr_n & clr_n;
  uja : entity work.ttl7476
    port map (clk => clk, j => "11", k => "11", cp => cp_a,
              pre_n => "11", clr_n => clr_2, q => ffa_q, qn => open);
  ujb : entity work.ttl7476
    port map (clk => clk, j => "11", k => "11", cp => cp_b,
              pre_n => "11", clr_n => clr_2, q => ffb_q, qn => open);
  cnt_asin <= ffb_q(1) & ffb_q(0) & ffa_q(1) & ffa_q(0);

  uc : entity work.ttl74161
    port map (clk => clk, cp => cp_cont, clr_n => clr_n, load_n => '1',
              enp => '1', ent => '1', d => "0000", q => cnt_sinc, rco => rco);

  ---------------------------------------------------------------------
  -- Modo 3: ASM, detector de 1-0-1-1 (Moore, con traslape)
  ---------------------------------------------------------------------
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        est <= E0; hist <= "0000";
      elsif paso_p = '1' and modo = "11" then
        hist <= hist(2 downto 0) & sw(0);
        case est is
          when E0    => if sw(0) = '1' then est <= E1;    else est <= E0;  end if;
          when E1    => if sw(0) = '0' then est <= E10;   else est <= E1;  end if;
          when E10   => if sw(0) = '1' then est <= E101;  else est <= E0;  end if;
          when E101  => if sw(0) = '1' then est <= E1011; else est <= E10; end if;
          when E1011 => if sw(0) = '1' then est <= E1;    else est <= E10; end if;
        end case;
      end if;
    end if;
  end process;
  with est select
    est_num <= x"0" when E0, x"1" when E1, x"2" when E10,
               x"3" when E101, x"4" when E1011;

  ---------------------------------------------------------------------
  -- Salidas segun el modo
  ---------------------------------------------------------------------
  process(modo, led0, led1, sw, s_nand, c_nand, s_ref, c_ref, q_nor, qn_nor,
          q_nand, qn_nand, cnt_asin, cnt_sinc, rco, est, est_num, hist)
  begin
    hex    <= "00" & std_logic_vector(modo) & x"000";
    alarma <= '0';
    case modo is
      when "00" =>
        led <= led0;
        hex(11 downto 0) <= "000" & sw(2) & "000" & sw(1) & "000" & sw(0);
        if s_nand /= s_ref or c_nand /= c_ref then alarma <= '1'; end if;
      when "01" =>
        led <= led1;
        hex(7 downto 0) <= "000" & q_nand & "000" & q_nor;
        if q_nor = qn_nor or q_nand = qn_nand then alarma <= '1'; end if;
      when "10" =>
        led <= rco & "000" & cnt_asin;
        hex(7 downto 0) <= cnt_asin & cnt_sinc;
      when others =>
        led <= "0000" & hist;
        hex(3 downto 0) <= est_num;
        if est = E1011 then alarma <= '1'; end if;
    end case;
  end process;

  uart_tx <= '1';                     -- esta practica no usa la UART
  ---------------------------------------------------------------------
  -- Texto para el LCD 16x2
  ---------------------------------------------------------------------
  lcd1 <= pad16(txt("M0 A=") & bitc(a) & txt(" B=") & bitc(b) & txt(" Ci=") & bitc(ci)) when modo = "00" else
          pad16(txt("M1 SR=") & bitc(sw(0)) & bitc(sw(1)) & txt(" S'R'=") & bitc(sw(2)) & bitc(sw(3))) when modo = "01" else
          pad16(txt("M2 CONTADOR 2Hz")) when modo = "10" and sw(7) = '1' else
          pad16(txt("M2 CONTADOR BTN")) when modo = "10" else
          pad16(txt("M3 ASM 1011 E=") & hexs(est_num));
  lcd2 <= pad16(txt("S=") & bitc(s_nand) & txt(" C=") & bitc(c_nand) & txt(" REF ") & bitc(s_ref) & bitc(c_ref)) when modo = "00" else
          pad16(txt("NOR Q=") & bitc(q_nor) & txt(" NAND Q=") & bitc(q_nand)) when modo = "01" else
          pad16(txt("AS=") & bin(cnt_asin) & txt(" SI=") & bin(cnt_sinc)) when modo = "10" else
          pad16(txt("BITS=") & bin(hist) & txt(" DETECT")) when est = E1011 else
          pad16(txt("BITS=") & bin(hist));
end architecture;
