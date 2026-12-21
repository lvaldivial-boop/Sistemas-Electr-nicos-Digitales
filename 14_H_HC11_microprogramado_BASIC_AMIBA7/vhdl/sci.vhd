-- ==========================================================================
--  sci.vhd
--  Interfaz de comunicación serie (SCI) tipo 68HC11, conectada al canal B
--  del FT2232 de la tarjeta (puerto COM en la PC, p. ej. PuTTY).
--  Formato fijo 8N1 a BAUD bits/s (por omisión 9600).
--
--  Registros (mismas direcciones que el 68HC11):
--     $102B BAUD   lectura: 0 (la velocidad la fija el genérico BAUD)
--     $102C SCCR1  lectura: 0
--     $102D SCCR2  lectura/escritura (se guarda; TE y RE siempre activos)
--     $102E SCSR   bit 7 TDRE: se puede escribir un dato a transmitir
--                  bit 6 TC  : transmisión terminada
--                  bit 5 RDRF: hay un dato recibido
--                  bit 3 OR  : se perdió un dato (FIFO llena)
--     $102F SCDR   lectura: dato recibido (lo saca de la FIFO)
--                  escritura: dato a transmitir
--  Diferencias con el 68HC11: la recepción tiene una FIFO de 16 bytes (para
--  poder pegar archivos S19 en PuTTY) y la SCI no genera interrupciones.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sci is
  generic (
    CLK_HZ : integer := 50000000;
    BAUD   : integer := 9600
  );
  port (
    clk     : in  std_logic;
    ce      : in  std_logic;
    rst     : in  std_logic;
    sel     : in  std_logic;                      -- dirección en $10xx
    as_i    : in  std_logic;
    esc     : in  std_logic;
    dir     : in  std_logic_vector(7 downto 0);
    din     : in  std_logic_vector(7 downto 0);
    dout    : out std_logic_vector(7 downto 0);
    mio     : out std_logic;                      -- '1' si la dirección es de la SCI
    rxd     : in  std_logic;                      -- desde el FT2232
    txd     : out std_logic                       -- hacia el FT2232
  );
end entity;

architecture rtl of sci is
  constant DIV : integer := CLK_HZ / BAUD;

  -- transmisor
  signal tx_ocupado : std_logic := '0';
  signal tx_reg     : std_logic_vector(9 downto 0) := (others => '1');
  signal tx_bits    : integer range 0 to 10 := 0;
  signal tx_cuenta  : integer range 0 to DIV := 0;

  -- receptor
  signal rx_s       : std_logic_vector(2 downto 0) := (others => '1');
  signal rx_activo  : std_logic := '0';
  signal rx_cuenta  : integer range 0 to DIV + DIV/2 := 0;
  signal rx_bits    : integer range 0 to 9 := 0;
  signal rx_reg     : std_logic_vector(7 downto 0) := (others => '0');
  signal rx_listo   : std_logic := '0';

  -- FIFO de recepción
  type t_fifo is array (0 to 15) of std_logic_vector(7 downto 0);
  signal fifo       : t_fifo := (others => (others => '0'));
  signal p_esc, p_lec : unsigned(3 downto 0) := (others => '0');
  signal n_datos    : integer range 0 to 16 := 0;
  signal ovr        : std_logic := '0';
  signal sccr2      : std_logic_vector(7 downto 0) := x"0C";

  signal es_mio, lee_scdr, esc_scdr, esc_sccr2 : std_logic;
  signal rdrf, tdre : std_logic;
begin
  es_mio    <= '1' when sel = '1' and (dir = x"2B" or dir = x"2C" or dir = x"2D" or
                                       dir = x"2E" or dir = x"2F") else '0';
  lee_scdr  <= ce and as_i and (not esc) and es_mio when dir = x"2F" else '0';
  esc_scdr  <= ce and as_i and esc and es_mio when dir = x"2F" else '0';
  esc_sccr2 <= ce and as_i and esc and es_mio when dir = x"2D" else '0';
  rdrf      <= '1' when n_datos /= 0 else '0';
  tdre      <= not tx_ocupado;

  -- ------------------------------------------------------------ transmisor 8N1
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        tx_ocupado <= '0';
        tx_reg     <= (others => '1');
      elsif tx_ocupado = '0' then
        if esc_scdr = '1' then
          tx_reg     <= '1' & din & '0';           -- paro, datos, inicio
          tx_bits    <= 10;
          tx_cuenta  <= DIV - 1;
          tx_ocupado <= '1';
        end if;
      else
        if tx_cuenta = 0 then
          tx_reg    <= '1' & tx_reg(9 downto 1);
          tx_cuenta <= DIV - 1;
          if tx_bits = 1 then
            tx_ocupado <= '0';
          end if;
          tx_bits <= tx_bits - 1;
        else
          tx_cuenta <= tx_cuenta - 1;
        end if;
      end if;
    end if;
  end process;
  txd <= tx_reg(0);

  -- ------------------------------------------------------------ receptor 8N1
  process (clk)
  begin
    if rising_edge(clk) then
      rx_s     <= rx_s(1 downto 0) & rxd;
      rx_listo <= '0';
      if rx_activo = '0' then
        if rx_s(2) = '1' and rx_s(1) = '0' then    -- bit de inicio
          rx_activo <= '1';
          rx_cuenta <= DIV + DIV/2 - 1;            -- a la mitad del bit 0
          rx_bits   <= 0;
        end if;
      else
        if rx_cuenta = 0 then
          if rx_bits = 8 then                      -- bit de paro
            rx_activo <= '0';
            rx_listo  <= rx_s(1);                  -- descarta si no hay paro
          else
            rx_reg    <= rx_s(1) & rx_reg(7 downto 1);
            rx_bits   <= rx_bits + 1;
            rx_cuenta <= DIV - 1;
          end if;
        else
          rx_cuenta <= rx_cuenta - 1;
        end if;
      end if;
    end if;
  end process;

  -- ------------------------------------------------------------ FIFO y registros
  process (clk)
    variable n : integer range 0 to 16;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        p_esc   <= (others => '0');
        p_lec   <= (others => '0');
        n_datos <= 0;
        ovr     <= '0';
        sccr2   <= x"0C";
      else
        n := n_datos;
        if lee_scdr = '1' then
          ovr <= '0';
          if n /= 0 then
            p_lec <= p_lec + 1;
            n := n - 1;
          end if;
        end if;
        if rx_listo = '1' then
          if n_datos < 16 then
            fifo(to_integer(p_esc)) <= rx_reg;
            p_esc <= p_esc + 1;
            n := n + 1;
          else
            ovr <= '1';
          end if;
        end if;
        n_datos <= n;
        if esc_sccr2 = '1' then
          sccr2 <= din;
        end if;
      end if;
    end if;
  end process;

  process (dir, sccr2, tdre, rdrf, ovr, fifo, p_lec)
  begin
    case dir is
      when x"2D"  => dout <= sccr2;
      when x"2E"  => dout <= tdre & tdre & rdrf & '0' & ovr & "000";
      when x"2F"  => dout <= fifo(to_integer(p_lec));
      when others => dout <= x"00";
    end case;
  end process;

  mio <= es_mio;
end architecture;
