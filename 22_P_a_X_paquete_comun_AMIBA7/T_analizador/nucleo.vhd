-- nucleo.vhd (practica T) : analizador logico de 8 canales dentro del FPGA.
-- Captura 512 muestras de 8 senales internas en memoria del FPGA y las envia
-- por la UART como texto; analizador.py las convierte a .vcd para GTKWave o
-- PulseView. Sirve para "constatar los estados logicos" sin analizador externo
-- y sin Arduino.
--
-- Circuito observado (canales):
--   ch0 = 555 astable (R1 = R2 = 1 k, C = 1 uF: 480 Hz)   ch1..ch4 = Q0..Q3 de un 74LS161
--   que cuenta los pulsos del 555
--   ch5 = RCO del 74LS161     ch6 = boton paso     ch7 = linea RX de la UART
--   (ch7 permite ver la trama serie de una tecla escrita en PuTTY)
--
-- Configuracion con los switches (se lee al armar):
--   sw(2..0) periodo de muestreo: 0 = 20 ns, 1 = 100 ns, 2 = 1 us, 3 = 10 us,
--            4 = 100 us, 5 = 1 ms, 6 = 10 ms, 7 = 100 ms
--   sw(5..3) canal de disparo
--   sw(7..6) disparo: 00 inmediato, 01 flanco de subida, 10 flanco de bajada,
--            11 nivel alto
-- paso arma el analizador; al terminar la captura se envia sola por la UART.
-- aux reenvia la ultima captura.
-- hex(15..12) = estado (0 espera, 1 armado, 2 capturando, 3 enviando),
-- hex(8..0) = muestra actual; led = canales en vivo; alarma = disparo ocurrido.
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
  -- circuito observado
  constant R1 : unsigned(19 downto 0) := to_unsigned(1_000, 20);
  constant R2 : unsigned(19 downto 0) := to_unsigned(1_000, 20);
  signal rst_n, uno, s555 : std_logic;
  signal q161 : std_logic_vector(3 downto 0);
  signal rco  : std_logic;
  signal rx_s1, rx_s2 : std_logic := '1';
  signal ch, ch_ant : std_logic_vector(7 downto 0) := (others => '0');

  -- captura
  type mem_t is array (0 to 511) of std_logic_vector(7 downto 0);
  signal mem : mem_t;
  type est_t is (ESPERA, ARMADO, CAPTURA, ENVIO);
  signal est : est_t := ESPERA;
  type per_t is array (0 to 7) of natural;
  constant PERIODO : per_t := (1, 5, 50, 500, 5_000, 50_000, 500_000, 5_000_000);
  signal cfg      : std_logic_vector(7 downto 0) := (others => '0');
  signal div      : natural range 0 to 5_000_000 := 0;
  signal idx      : unsigned(8 downto 0) := (others => '0');
  signal disparo  : std_logic := '0';
  signal paso_p, aux_p : std_logic;
  signal tch, tch_ant : std_logic;

  -- envio
  signal wr       : std_logic := '0';
  signal byte     : std_logic_vector(7 downto 0) := (others => '0');
  signal llena    : std_logic;
  signal linea    : unsigned(9 downto 0) := (others => '0');   -- 0 = encabezado, 1..512, 513 = fin
  signal k        : natural range 0 to 15 := 0;
  signal dato_rd  : std_logic_vector(7 downto 0) := (others => '0');
  signal num      : unsigned(11 downto 0);                    -- numero de muestra (linea - 1)

  function hexc(n : unsigned(3 downto 0)) return std_logic_vector is
  begin
    if n < 10 then return std_logic_vector(resize(n, 8) + 48);
    else           return std_logic_vector(resize(n, 8) + 55); end if;
  end function;
  function bitc(b : std_logic) return std_logic_vector is
  begin
    if b = '1' then return x"31"; else return x"30"; end if;
  end function;
  signal cf       : std_logic_vector(7 downto 0);
  function per_txt(c : std_logic_vector(2 downto 0)) return std_logic_vector is
  begin
    case c is
      when "000"  => return txt(" 20ns");
      when "001"  => return txt("100ns");
      when "010"  => return txt("  1us");
      when "011"  => return txt(" 10us");
      when "100"  => return txt("100us");
      when "101"  => return txt("  1ms");
      when "110"  => return txt(" 10ms");
      when others => return txt("100ms");
    end case;
  end function;
  function disp_txt(c : std_logic_vector(1 downto 0)) return std_logic_vector is
  begin
    case c is
      when "00"   => return txt("INM");
      when "01"   => return txt("SUB");
      when "10"   => return txt("BAJ");
      when others => return txt("ALT");
    end case;
  end function;
begin
  rst_n <= not rst;
  uno   <= '1';

  u555 : entity work.ne555_astable
    generic map (CLK_HZ => CLK_HZ, C_NF => 1_000)
    port map (clk => clk, reset_n => rst_n, r1 => R1, r2 => R2, q => s555);
  u161 : entity work.ttl74161
    port map (clk => clk, cp => s555, clr_n => rst_n, load_n => uno,
              enp => uno, ent => uno, d => "0000", q => q161, rco => rco);

  process(clk)
  begin
    if rising_edge(clk) then
      rx_s1 <= uart_rx; rx_s2 <= rx_s1;
      ch_ant <= ch;
    end if;
  end process;
  ch <= rx_s2 & paso & rco & q161 & s555;

  u_fp : entity work.flanco port map (clk => clk, x => paso, p => paso_p);
  u_fa : entity work.flanco port map (clk => clk, x => aux,  p => aux_p);

  num <= resize(linea - 1, 12);

  tch     <= ch(to_integer(unsigned(cfg(5 downto 3))));
  tch_ant <= ch_ant(to_integer(unsigned(cfg(5 downto 3))));

  process(clk)
  begin
    if rising_edge(clk) then
      wr <= '0';
      dato_rd <= mem(to_integer(linea(8 downto 0) - 1));
      if rst = '1' then
        est <= ESPERA; disparo <= '0'; idx <= (others => '0');
      else
        case est is
          when ESPERA =>
            if paso_p = '1' then
              cfg <= sw; disparo <= '0'; est <= ARMADO;
            elsif aux_p = '1' then
              linea <= (others => '0'); k <= 0; est <= ENVIO;
            end if;

          when ARMADO =>
            if (cfg(7 downto 6) = "00") or
               (cfg(7 downto 6) = "01" and tch = '1' and tch_ant = '0') or
               (cfg(7 downto 6) = "10" and tch = '0' and tch_ant = '1') or
               (cfg(7 downto 6) = "11" and tch = '1') then
              disparo <= '1'; idx <= (others => '0'); div <= 0; est <= CAPTURA;
            end if;

          when CAPTURA =>
            if div = 0 then
              mem(to_integer(idx)) <= ch;
              if idx = 511 then
                linea <= (others => '0'); k <= 0; est <= ENVIO;
              end if;
              idx <= idx + 1;
            end if;
            if div = PERIODO(to_integer(unsigned(cfg(2 downto 0)))) - 1 then
              div <= 0;
            else
              div <= div + 1;
            end if;

          when ENVIO =>
            -- Linea 0: "#T=d\r\n"; lineas 1..512: "iii bbbbbbbb\r\n"; 513: "#FIN\r\n"
            if wr = '0' and llena = '0' then
              wr <= '1';
              if linea = 0 then
                case k is
                  when 0 => byte <= x"23";             -- #
                  when 1 => byte <= x"54";             -- T
                  when 2 => byte <= x"3D";             -- =
                  when 3 => byte <= hexc(unsigned('0' & cfg(2 downto 0)));
                  when 4 => byte <= x"0D";
                  when others => byte <= x"0A";
                end case;
                if k = 5 then k <= 0; linea <= linea + 1; else k <= k + 1; end if;
              elsif linea = 513 then
                case k is
                  when 0 => byte <= x"23";
                  when 1 => byte <= x"46";             -- F
                  when 2 => byte <= x"49";             -- I
                  when 3 => byte <= x"4E";             -- N
                  when 4 => byte <= x"0D";
                  when others => byte <= x"0A";
                end case;
                if k = 5 then est <= ESPERA; else k <= k + 1; end if;
              else
                -- dato_rd ya tiene mem(linea - 1): la direccion cambio al
                -- terminar la linea anterior y k = 0 envia un caracter que
                -- no depende del dato, asi que hay ciclos de sobra.
                case k is
                  when 0 => byte <= hexc(num(11 downto 8));
                  when 1 => byte <= hexc(num(7 downto 4));
                  when 2 => byte <= hexc(num(3 downto 0));
                  when 3 => byte <= x"20";
                  when 4 to 11 => byte <= bitc(dato_rd(11 - k));
                  when 12 => byte <= x"0D";
                  when others => byte <= x"0A";
                end case;
                if k = 13 then k <= 0; linea <= linea + 1; else k <= k + 1; end if;
              end if;
            end if;
        end case;
      end if;
    end if;
  end process;

  u_tx : entity work.uart_cola
    port map (clk => clk, rst_n => rst_n, wr => wr, dato => byte,
              llena => llena, vacia => open, tx => uart_tx);

  process(est, idx, linea)
  begin
    case est is
      when ESPERA  => hex <= x"0000";
      when ARMADO  => hex <= x"1000";
      when CAPTURA => hex <= x"2" & "000" & std_logic_vector(idx);
      when ENVIO   => hex <= x"3" & "00" & std_logic_vector(linea);
    end case;
  end process;
  led    <= ch;
  alarma <= disparo;
  -- Texto para el LCD 16x2: estado en la linea 1, configuracion en la linea 2
  -- (en espera muestra los switches en vivo; despues, la configuracion usada)
  cf   <= sw when est = ESPERA else cfg;
  lcd1 <= pad16(txt("ESPERA (PASO)")) when est = ESPERA else
          pad16(txt("ARMADO...")) when est = ARMADO else
          pad16(txt("CAPTURA ") & hexs("000" & std_logic_vector(idx))) when est = CAPTURA else
          pad16(txt("ENVIO ") & hexs("00" & std_logic_vector(linea)));
  lcd2 <= pad16(txt("P=") & per_txt(cf(2 downto 0)) & txt(" ") & disp_txt(cf(7 downto 6)) &
                txt(" CH") & hexs('0' & cf(5 downto 3)));
end architecture;
