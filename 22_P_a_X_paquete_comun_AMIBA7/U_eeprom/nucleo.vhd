-- nucleo.vhd (practica U) : programador y lector de una EEPROM 28C16 emulada.
-- El modelo eeprom28c reproduce el ciclo de escritura controlado por WE, el
-- tiempo de escritura tWC (1 ms) y el sondeo de datos en I/O7. El nucleo
-- maneja sus patitas (A, D, CE', OE', WE') como lo haria un programador real.
--
-- Modos (aux los recorre; el digito izquierdo muestra el modo en 0 y 1):
--   0  PROGRAMADOR POR UART (PuTTY a 115200 8N1, con eco):
--        W aaa dd   escribe el byte dd en la direccion aaa (hexadecimal)
--        R aaa      lee la direccion aaa
--        D aaa      vuelca 16 bytes desde aaa
--      Cada orden termina con Enter. Respuestas: "OK", el dato o el volcado.
--      hex = ultima direccion, led = ultimo dato.
--   1  PROGRAMADOR MANUAL (como con dip switches): sw = dato; paso escribe en
--      la direccion del puntero y lo incrementa (reset lo regresa a 0).
--      hex(11..0) = puntero, led = dato leido en el puntero.
--   2  DECODIFICADOR DECIMAL: la EEPROM convierte sw a decimal, como en el
--      registro de salida de la computadora de 8 bits. Para cada digito d
--      (0 a 3) se lee la direccion  signo & d & sw  y su nibble bajo se
--      muestra en el digito d. paso alterna sin signo / con signo (en el modo
--      con signo el digito izquierdo vale 1 si el numero es negativo).
--      Requiere la tabla de gen_eeprom.py (archivo inicial o por UART).
--   alarma = la EEPROM esta ocupada (tWC en curso).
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
  constant AB : natural := 11;                       -- 28C16: 2 K x 8
  -- patitas de la EEPROM
  signal e_a    : std_logic_vector(AB-1 downto 0) := (others => '0');
  signal e_din  : std_logic_vector(7 downto 0) := (others => '0');
  signal e_dout : std_logic_vector(7 downto 0);
  signal e_ce_n, e_oe_n, e_we_n : std_logic := '1';
  signal e_doe, e_listo : std_logic;

  -- acceso a la EEPROM
  type acc_t is (A_LIBRE, A_RD1, A_RD2, A_RD3, A_WR1, A_WR2, A_WR3, A_POLL1, A_POLL2);
  signal acc     : acc_t := A_LIBRE;
  signal pide_rd, pide_wr : std_logic := '0';
  signal p_dir   : std_logic_vector(AB-1 downto 0) := (others => '0');
  signal p_dato  : std_logic_vector(7 downto 0) := (others => '0');
  signal leido   : std_logic_vector(7 downto 0) := (others => '0');
  signal hecho   : std_logic := '0';
  signal t_we    : natural range 0 to 7 := 0;

  -- modos
  signal modo    : unsigned(1 downto 0) := "00";
  signal aux_p, paso_p : std_logic;
  signal puntero : unsigned(AB-1 downto 0) := (others => '0');
  signal signo   : std_logic := '0';
  signal dig     : unsigned(1 downto 0) := "00";
  type dig_t is array (0 to 3) of std_logic_vector(3 downto 0);
  signal digitos : dig_t := (others => x"0");
  signal ult_dir : std_logic_vector(15 downto 0) := (others => '0');
  signal ult_dat : std_logic_vector(7 downto 0) := (others => '0');

  -- UART
  signal rx_dat  : std_logic_vector(7 downto 0);
  signal rx_ok   : std_logic;
  signal wr      : std_logic := '0';
  signal byte    : std_logic_vector(7 downto 0) := (others => '0');
  signal llena   : std_logic;
  signal rst_n   : std_logic;
  type cmd_t is (C_ESPERA, C_EJEC, C_RESP);
  signal cst     : cmd_t := C_ESPERA;
  signal letra   : std_logic_vector(7 downto 0) := x"00";
  signal arg1, arg2 : unsigned(15 downto 0) := (others => '0');
  signal narg    : natural range 0 to 2 := 0;
  signal en_hex  : std_logic := '0';
  signal con_letra : std_logic := '0';
  -- respuesta: hasta 60 caracteres en un buffer
  type buf_t is array (0 to 63) of std_logic_vector(7 downto 0);
  signal buf     : buf_t;
  signal nbuf, ibuf : natural range 0 to 63 := 0;
  signal cuenta  : natural range 0 to 16 := 0;      -- bytes del volcado
  signal fase    : natural range 0 to 3 := 0;
  signal eco     : std_logic_vector(7 downto 0) := x"00";
  signal eco_pend : std_logic := '0';

  function hexc(n : std_logic_vector(3 downto 0)) return std_logic_vector is
    variable v : unsigned(7 downto 0);
  begin
    v := resize(unsigned(n), 8);
    if v < 10 then return std_logic_vector(v + 48);
    else           return std_logic_vector(v + 55); end if;
  end function;
  -- valor de un caracter hexadecimal; 16 si no lo es
  function hexv(c : std_logic_vector(7 downto 0)) return natural is
    variable v : natural;
  begin
    v := to_integer(unsigned(c));
    if v >= 48 and v <= 57 then return v - 48;
    elsif v >= 65 and v <= 70 then return v - 55;
    elsif v >= 97 and v <= 102 then return v - 87;
    else return 16; end if;
  end function;
  signal d3c     : std_logic_vector(7 downto 0);
begin
  rst_n <= not rst;

  ue : entity work.eeprom28c
    generic map (ADDR_BITS => AB, T_WC => CLK_HZ / 1000)
    port map (clk => clk, a => e_a, d_in => e_din, ce_n => e_ce_n,
              oe_n => e_oe_n, we_n => e_we_n, d_out => e_dout,
              d_oe => e_doe, listo => e_listo);

  ---------------------------------------------------------------------
  -- Ciclos de bus de la EEPROM
  --   lectura : CE' = 0, OE' = 0, se espera y se captura D
  --   escritura: CE' = 0, OE' = 1, WE' baja 100 ns (5 ciclos) y sube;
  --              despues se lee (sondeo) hasta que D7 sea igual al dato.
  ---------------------------------------------------------------------
  process(clk)
  begin
    if rising_edge(clk) then
      hecho <= '0';
      if rst = '1' then
        acc <= A_LIBRE; e_ce_n <= '1'; e_oe_n <= '1'; e_we_n <= '1';
      else
        case acc is
          when A_LIBRE =>
            e_ce_n <= '1'; e_oe_n <= '1'; e_we_n <= '1';
            if pide_wr = '1' then
              e_a <= p_dir; e_din <= p_dato; e_ce_n <= '0'; acc <= A_WR1;
            elsif pide_rd = '1' then
              e_a <= p_dir; e_ce_n <= '0'; e_oe_n <= '0'; acc <= A_RD1;
            end if;
          when A_RD1 => acc <= A_RD2;
          when A_RD2 => acc <= A_RD3;
          when A_RD3 =>
            leido <= e_dout; hecho <= '1';
            e_ce_n <= '1'; e_oe_n <= '1'; acc <= A_LIBRE;
          when A_WR1 =>
            e_we_n <= '0'; t_we <= 0; acc <= A_WR2;
          when A_WR2 =>
            if t_we = 4 then e_we_n <= '1'; acc <= A_WR3;
            else t_we <= t_we + 1; end if;
          when A_WR3 =>
            e_oe_n <= '0'; acc <= A_POLL1;
          when A_POLL1 =>
            acc <= A_POLL2;
          when A_POLL2 =>
            if e_dout(7) = p_dato(7) then
              leido <= e_dout; hecho <= '1';
              e_ce_n <= '1'; e_oe_n <= '1'; acc <= A_LIBRE;
            else
              acc <= A_POLL1;
            end if;
        end case;
      end if;
    end if;
  end process;

  ---------------------------------------------------------------------
  -- Modos, ordenes por UART y decodificador decimal
  ---------------------------------------------------------------------
  u_fa : entity work.flanco port map (clk => clk, x => aux,  p => aux_p);
  u_fp : entity work.flanco port map (clk => clk, x => paso, p => paso_p);
  u_rx : entity work.uart_rx port map (clk => clk, rst_n => rst_n, rx => uart_rx,
                                       data => rx_dat, valid => rx_ok);

  process(clk)
    variable h : natural;
  begin
    if rising_edge(clk) then
      pide_rd <= '0'; pide_wr <= '0'; wr <= '0';
      if rst = '1' then
        modo <= "00"; puntero <= (others => '0'); signo <= '0';
        cst <= C_ESPERA; narg <= 0; nbuf <= 0; con_letra <= '0'; ibuf <= 0; eco_pend <= '0';
        fase <= 0;
      else
        if aux_p = '1' then
          if modo = "10" then modo <= "00"; else modo <= modo + 1; end if;
          fase <= 0;
        end if;

        -- salida de caracteres: primero el eco, luego el buffer de respuesta
        if wr = '0' and llena = '0' then
          if eco_pend = '1' then
            byte <= eco; wr <= '1'; eco_pend <= '0';
          elsif ibuf < nbuf then
            byte <= buf(ibuf); wr <= '1'; ibuf <= ibuf + 1;
          end if;
        end if;

        case modo is
          ------------------------------------------------------- modo 0
          when "00" =>
            case cst is
              when C_ESPERA =>
                if rx_ok = '1' then
                  eco <= rx_dat; eco_pend <= '1';
                  h := hexv(rx_dat);
                  if rx_dat = x"0D" then
                    cst <= C_EJEC;
                  elsif con_letra = '0' and rx_dat /= x"20" then
                    letra <= rx_dat and x"DF";          -- primer caracter: la orden (a mayuscula)
                    con_letra <= '1';
                    arg1 <= (others => '0'); arg2 <= (others => '0');
                    en_hex <= '0'; narg <= 0;
                  elsif rx_dat = x"20" then
                    if en_hex = '1' then narg <= narg + 1; en_hex <= '0'; end if;
                  elsif h < 16 then
                    en_hex <= '1';
                    if narg = 0 then
                      arg1 <= arg1(11 downto 0) & to_unsigned(h, 4);
                    else
                      arg2 <= arg2(11 downto 0) & to_unsigned(h, 4);
                    end if;
                  end if;
                end if;

              when C_EJEC =>
                -- espera a que se termine de enviar la respuesta anterior
                if ibuf = nbuf and acc = A_LIBRE then
                  ibuf <= 0; nbuf <= 0;
                  p_dir <= std_logic_vector(arg1(AB-1 downto 0));
                  p_dato <= std_logic_vector(arg2(7 downto 0));
                  ult_dir <= std_logic_vector(arg1);
                  cuenta <= 0;
                  if letra = x"57" then                 -- W
                    pide_wr <= '1'; cst <= C_RESP;
                  elsif letra = x"52" or letra = x"44" then   -- R o D
                    pide_rd <= '1'; cst <= C_RESP;
                    if letra = x"44" then
                      -- encabezado del volcado: "\naaa:"
                      buf(0) <= x"0A";
                      buf(1) <= hexc("0" & std_logic_vector(arg1(10 downto 8)));
                      buf(2) <= hexc(std_logic_vector(arg1(7 downto 4)));
                      buf(3) <= hexc(std_logic_vector(arg1(3 downto 0)));
                      buf(4) <= x"3A";
                      nbuf <= 5;
                    else
                      buf(0) <= x"0A"; nbuf <= 1;
                    end if;
                  else
                    buf(0) <= x"0A"; buf(1) <= x"3F";   -- "?"
                    buf(2) <= x"0D"; buf(3) <= x"0A"; nbuf <= 4;
                    cst <= C_ESPERA;
                  end if;
                  narg <= 0; en_hex <= '0'; con_letra <= '0';
                end if;

              when C_RESP =>
                if hecho = '1' then
                  ult_dat <= leido;
                  if letra = x"57" then
                    buf(nbuf)     <= x"0A"; buf(nbuf + 1) <= x"4F";   -- O
                    buf(nbuf + 2) <= x"4B";                           -- K
                    buf(nbuf + 3) <= x"0D"; buf(nbuf + 4) <= x"0A";
                    nbuf <= nbuf + 5; cst <= C_ESPERA;
                  elsif letra = x"52" then
                    buf(nbuf)     <= hexc(leido(7 downto 4));
                    buf(nbuf + 1) <= hexc(leido(3 downto 0));
                    buf(nbuf + 2) <= x"0D"; buf(nbuf + 3) <= x"0A";
                    nbuf <= nbuf + 4; cst <= C_ESPERA;
                  else                                  -- D: 16 bytes
                    buf(nbuf)     <= x"20";
                    buf(nbuf + 1) <= hexc(leido(7 downto 4));
                    buf(nbuf + 2) <= hexc(leido(3 downto 0));
                    if cuenta = 15 then
                      buf(nbuf + 3) <= x"0D"; buf(nbuf + 4) <= x"0A";
                      nbuf <= nbuf + 5; cst <= C_ESPERA;
                    else
                      nbuf <= nbuf + 3; cuenta <= cuenta + 1;
                      p_dir <= std_logic_vector(unsigned(p_dir) + 1);
                      pide_rd <= '1';
                    end if;
                  end if;
                end if;
            end case;

          ------------------------------------------------------- modo 1
          when "01" =>
            case fase is
              when 0 =>                                 -- leer el puntero
                if acc = A_LIBRE and pide_rd = '0' then
                  p_dir <= std_logic_vector(puntero); pide_rd <= '1'; fase <= 1;
                end if;
              when 1 =>
                if hecho = '1' then ult_dat <= leido; fase <= 2; end if;
              when 2 =>                                 -- espera paso
                if paso_p = '1' then
                  p_dir <= std_logic_vector(puntero); p_dato <= sw;
                  pide_wr <= '1'; fase <= 3;
                end if;
              when others =>
                if hecho = '1' then
                  puntero <= puntero + 1; fase <= 0;
                end if;
            end case;

          ------------------------------------------------------- modo 2
          when others =>
            if paso_p = '1' then signo <= not signo; end if;
            case fase is
              when 0 =>
                if acc = A_LIBRE and pide_rd = '0' then
                  p_dir <= signo & std_logic_vector(dig) & sw;
                  pide_rd <= '1'; fase <= 1;
                end if;
              when others =>
                if hecho = '1' then
                  digitos(to_integer(dig)) <= leido(3 downto 0);
                  if dig = 0 then ult_dat <= leido; end if;
                  dig <= dig + 1; fase <= 0;
                end if;
            end case;
        end case;
      end if;
    end if;
  end process;

  u_tx : entity work.uart_cola
    port map (clk => clk, rst_n => rst_n, wr => wr, dato => byte,
              llena => llena, vacia => open, tx => uart_tx);

  process(modo, ult_dir, puntero, digitos)
  begin
    case modo is
      when "00"   => hex <= ult_dir;
                     hex(15 downto 12) <= x"0";
      when "01"   => hex <= x"1" & "0" & std_logic_vector(puntero);
      when others => hex <= digitos(3) & digitos(2) & digitos(1) & digitos(0);
    end case;
  end process;
  led    <= ult_dat;
  alarma <= not e_listo;
  -- Texto para el LCD 16x2
  d3c  <= x"2D" when signo = '1' and digitos(3) = x"1" else hexs(digitos(3));
  lcd1 <= pad16(txt("PROG UART 115200")) when modo = "00" else
          pad16(txt("MANUAL  SW=") & hexs(sw)) when modo = "01" else
          pad16(txt("DEC CON SIGNO")) when signo = '1' else
          pad16(txt("DEC SIN SIGNO"));
  lcd2 <= pad16(txt("DIR=") & hexs(ult_dir(11 downto 0)) & txt(" DATO=") & hexs(ult_dat)) when modo = "00" else
          pad16(txt("PTR=") & hexs('0' & std_logic_vector(puntero)) & txt(" DATO=") & hexs(ult_dat)) when modo = "01" else
          pad16(txt("SW=") & hexs(sw) & txt("h -> ") & d3c & hexs(digitos(2)) & hexs(digitos(1)) & hexs(digitos(0)));
end architecture;
