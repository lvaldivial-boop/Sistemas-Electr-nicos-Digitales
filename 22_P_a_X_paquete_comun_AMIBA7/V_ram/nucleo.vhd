-- nucleo.vhd (practica V) : modulo de memoria RAM de 16 x 8 con dos 74LS189
-- (o 74LS289), como el de la computadora de 8 bits de protoboard.
--
--   MAR     : 74LS173 (4 bits), carga desde el bus con MI.
--   Dir.    : 74LS157 elige la direccion: MAR (corrida) o "dip" de direccion (programa).
--   Dato    : dos 74LS157 eligen el dato a escribir: bus (corrida) o switches (programa).
--   RAM     : dos 74LS189 de 16 x 4. Sus salidas estan INVERTIDAS, por eso
--             pasan por inversores 74LS04 antes del 74LS245 que las pone en el bus.
--   PC      : 74LS161; un 74LS245 lo pone en el bus (CO).
--   Paso T  : un 74LS74 conectado como flip-flop T (D = Q') alterna T0 / T1.
--   OUT     : dos 74LS173 que leen del bus (OI); se ven en los LED.
--
-- Modos (aux los recorre):
--   0 PROGRAMA / DIRECCION : paso copia sw(3..0) en el "dip" de direccion.
--   1 PROGRAMA / DATO      : mientras paso esta presionado, WE' = 0 y se
--                            escribe sw en la direccion; al soltarlo la
--                            direccion avanza sola.
--     hex(11..8) = direccion, hex(7..0) = contenido de esa direccion
--   2 CORRIDA : cada paso es un pulso de reloj.
--       T0: CO, MI       MAR <- PC
--       T1: RO, OI, CE   OUT <- RAM[MAR], PC <- PC + 1
--     hex(11..8) = MAR, hex(7..0) = bus, led = OUT
--   hex(15..12) = modo (en corrida: 2 en T0, 3 en T1)
--   alarma = conflicto en el bus (no debe ocurrir)
-- USAR_289 = true cambia los 74LS189 por 74LS289 (colector abierto con pull-up).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lcd_texto_pkg.all;
use work.bus_pkg.all;

entity nucleo is
  generic (CLK_HZ   : natural := 50_000_000;
           USAR_289 : boolean := false);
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
  signal aux_p, paso_p, paso_baja : std_logic;
  signal paso_ant : std_logic := '0';
  signal prog   : std_logic;                       -- 1 en los modos de programa
  signal dip_dir : std_logic_vector(3 downto 0) := "0000";
  signal reloj  : std_logic;
  signal uno, cero, rst_n : std_logic;
  -- control
  signal t_q, t_qn : std_logic_vector(1 downto 0);
  signal t_d, t_cp, t_pre, t_clr : std_logic_vector(1 downto 0);
  signal co_n, mi_n, ro_n, oi_n, ce : std_logic;
  -- datos
  signal rbus, ro, dato_w, ram_val, ram_inv : std_logic_vector(7 downto 0);
  signal mar, pc, dir : std_logic_vector(3 downto 0);
  signal we_n   : std_logic;
  signal ram_oe_l, ram_oe_h : std_logic;
  signal pc_oe, ram_oe : std_logic;
  signal inv_a1, inv_y1, inv_a2, inv_y2 : std_logic_vector(5 downto 0);
  signal pc8    : std_logic_vector(7 downto 0);
  signal fuentes : slv8_array(0 to 1);
  signal oes    : std_logic_vector(1 downto 0);
  signal flot, conf : std_logic;
begin
  uno <= '1'; cero <= '0'; rst_n <= not rst;

  u_fa : entity work.flanco port map (clk => clk, x => aux,  p => aux_p);
  u_fp : entity work.flanco port map (clk => clk, x => paso, p => paso_p);
  process(clk)
  begin
    if rising_edge(clk) then
      paso_ant <= paso;
      if rst = '1' then
        modo <= "00"; dip_dir <= "0000";
      else
        if aux_p = '1' then
          if modo = "10" then modo <= "00"; else modo <= modo + 1; end if;
        end if;
        if modo = "00" and paso_p = '1' then dip_dir <= sw(3 downto 0); end if;
        if modo = "01" and paso_baja = '1' then
          dip_dir <= std_logic_vector(unsigned(dip_dir) + 1);
        end if;
      end if;
    end if;
  end process;
  paso_baja <= paso_ant and not paso;
  prog  <= '0' when modo = "10" else '1';
  reloj <= paso when modo = "10" else '0';

  -- Paso T: 74LS74 como flip-flop T (solo se usa el primero)
  t_d   <= '0' & t_qn(0);
  t_cp  <= '0' & reloj;
  t_pre <= "11";
  t_clr <= '1' & rst_n;
  ut : entity work.ttl7474
    port map (clk => clk, d => t_d, cp => t_cp, pre_n => t_pre, clr_n => t_clr,
              q => t_q, qn => t_qn);

  -- Palabra de control
  co_n <= '0' when prog = '0' and t_q(0) = '0' else '1';   -- T0
  mi_n <= '0' when prog = '0' and t_q(0) = '0' else '1';   -- T0
  ro_n <= '0' when prog = '0' and t_q(0) = '1' else '1';   -- T1
  oi_n <= '0' when prog = '0' and t_q(0) = '1' else '1';   -- T1
  ce   <= '1' when prog = '0' and t_q(0) = '1' else '0';   -- T1

  -- MAR
  umar : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => mi_n, g2_n => cero,
              m => uno, n => uno, d => rbus(3 downto 0), q => open,
              q_val => mar, q_oe => open);

  -- PC (74LS161) y su 74LS245 hacia el bus
  upc : entity work.ttl74161
    port map (clk => clk, cp => reloj, clr_n => rst_n, load_n => uno,
              enp => ce, ent => uno, d => "0000", q => pc, rco => open);
  pc8 <= "0000" & pc;
  upcb : entity work.ttl74245
    port map (a_in => pc8, b_in => rbus, dir => uno, oe_n => co_n,
              a_out => open, b_out => open, a_oe => open, b_oe => pc_oe);

  -- Multiplexores de direccion y de dato (74LS157)
  umd : entity work.ttl74157
    port map (a => mar, b => dip_dir, sel => prog, g_n => cero, y => dir);
  umw_l : entity work.ttl74157
    port map (a => rbus(3 downto 0), b => sw(3 downto 0), sel => prog, g_n => cero,
              y => dato_w(3 downto 0));
  umw_h : entity work.ttl74157
    port map (a => rbus(7 downto 4), b => sw(7 downto 4), sel => prog, g_n => cero,
              y => dato_w(7 downto 4));

  -- WE': solo en el modo 1 mientras paso esta presionado
  we_n <= '0' when modo = "01" and paso = '1' else '1';

  -- RAM: dos 74LS189 (o 74LS289)
  ur_l : entity work.ttl74189
    generic map (OC => USAR_289)
    port map (clk => clk, a => dir, d => dato_w(3 downto 0), cs_n => cero,
              we_n => we_n, o => open, o_val => ram_inv(3 downto 0), o_oe => ram_oe_l);
  ur_h : entity work.ttl74189
    generic map (OC => USAR_289)
    port map (clk => clk, a => dir, d => dato_w(7 downto 4), cs_n => cero,
              we_n => we_n, o => open, o_val => ram_inv(7 downto 4), o_oe => ram_oe_h);

  -- Inversores 74LS04 (dos chips: 6 + 2 compuertas)
  inv_a1 <= ram_inv(5 downto 0);
  inv_a2 <= "1111" & ram_inv(7 downto 6);
  ui1 : entity work.ttl7404 port map (a => inv_a1, y => inv_y1);
  ui2 : entity work.ttl7404 port map (a => inv_a2, y => inv_y2);
  ram_val <= inv_y2(1 downto 0) & inv_y1;

  -- 74LS245 de la RAM hacia el bus (RO)
  urb : entity work.ttl74245
    port map (a_in => ram_val, b_in => rbus, dir => uno, oe_n => ro_n,
              a_out => open, b_out => open, a_oe => open, b_oe => ram_oe);

  -- Bus
  fuentes(0) <= pc8;     oes(0) <= pc_oe;
  fuentes(1) <= ram_val; oes(1) <= ram_oe;
  ubus : entity work.bus_8
    generic map (N => 2)
    port map (val => fuentes, oe => oes, bus_out => rbus,
              flotando => flot, conflicto => conf);

  -- OUT
  uo_l : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => oi_n, g2_n => cero,
              m => uno, n => uno, d => rbus(3 downto 0), q => open,
              q_val => ro(3 downto 0), q_oe => open);
  uo_h : entity work.ttl74173
    port map (clk => clk, cp => reloj, clr => rst, g1_n => oi_n, g2_n => cero,
              m => uno, n => uno, d => rbus(7 downto 4), q => open,
              q_val => ro(7 downto 4), q_oe => open);

  process(modo, t_q, dip_dir, ram_val, mar, rbus, ro, sw)
  begin
    if modo = "10" then
      hex <= "001" & t_q(0) & mar & rbus;
      led <= ro;
    else
      hex <= "00" & std_logic_vector(modo) & dip_dir & ram_val;
      led <= sw;
    end if;
  end process;
  alarma  <= conf;
  uart_tx <= '1';
  -- Texto para el LCD 16x2
  lcd1 <= pad16(txt("PROG DIR  SW=") & hexs(sw(3 downto 0))) when modo = "00" else
          pad16(txt("PROG DATO SW=") & hexs(sw)) when modo = "01" else
          pad16(txt("CORRIDA T") & bitc(t_q(0)) & txt(" PC=") & hexs(pc));
  lcd2 <= pad16(txt("MAR=") & hexs(mar) & txt(" BUS=") & hexs(rbus) & txt(" O") & hexs(ro)) when modo = "10" else
          pad16(txt("[") & hexs(dip_dir) & txt("]=") & hexs(ram_val) & txt(" ") & bin(ram_val));
end architecture;
