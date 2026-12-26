-- controlador_dram.vhd  (Z.3)
-- Convierte peticiones de lectura y escritura (direccion de 8 bits) en la
-- secuencia RAS, CAS y precarga, e intercala un refresco de fila (solo RAS)
-- cada T_REF ciclos cuando ref_en = '1'. El refresco tiene prioridad.
--   Acceso:   IDLE -> RAS -> CAS -> DATO -> PRE   (5 ciclos)
--   Refresco: IDLE -> REF_RAS -> REF_PRE          (3 ciclos)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity controlador_dram is
  generic (T_REF : positive := 100);
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    ref_en   : in  std_logic;
    -- lado del usuario
    req      : in  std_logic;
    we       : in  std_logic;
    addr     : in  std_logic_vector(7 downto 0);   -- fila (7..4) | columna (3..0)
    wdata    : in  std_logic_vector(7 downto 0);
    rdata    : out std_logic_vector(7 downto 0);
    ack      : out std_logic;
    refresco : out std_logic;                       -- pulso por fila refrescada
    -- lado de la DRAM
    d_addr   : out std_logic_vector(3 downto 0);
    ras_n    : out std_logic;
    cas_n    : out std_logic;
    we_n     : out std_logic;
    d_din    : out std_logic_vector(7 downto 0);
    d_dout   : in  std_logic_vector(7 downto 0)
  );
end entity controlador_dram;

architecture rtl of controlador_dram is
  type estado_t is (S_IDLE, S_RAS, S_CAS, S_DATO, S_PRE, S_REF_RAS, S_REF_PRE);
  signal estado   : estado_t := S_IDLE;
  signal t_ref_c  : natural range 0 to T_REF - 1 := 0;
  signal pendiente: std_logic := '0';
  signal ref_fila : unsigned(3 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      ack      <= '0';
      refresco <= '0';
      if rst = '1' then
        estado    <= S_IDLE;
        t_ref_c   <= 0;
        pendiente <= '0';
        ref_fila  <= (others => '0');
        ras_n <= '1'; cas_n <= '1'; we_n <= '1';
      else
        -- temporizador de refresco
        if t_ref_c = T_REF - 1 then
          t_ref_c <= 0;
          if ref_en = '1' then
            pendiente <= '1';
          end if;
        else
          t_ref_c <= t_ref_c + 1;
        end if;

        case estado is
          when S_IDLE =>
            if pendiente = '1' then                 -- refresco solo con RAS
              d_addr    <= std_logic_vector(ref_fila);
              ras_n     <= '0';
              pendiente <= '0';
              estado    <= S_REF_RAS;
            elsif req = '1' then
              d_addr <= addr(7 downto 4);           -- fila
              ras_n  <= '0';
              estado <= S_RAS;
            end if;
          when S_RAS =>
            d_addr <= addr(3 downto 0);             -- columna
            cas_n  <= '0';
            we_n   <= not we;
            d_din  <= wdata;
            estado <= S_CAS;
          when S_CAS =>
            estado <= S_DATO;                       -- la DRAM entrega el dato
          when S_DATO =>
            rdata  <= d_dout;
            ras_n  <= '1'; cas_n <= '1'; we_n <= '1';
            ack    <= '1';
            estado <= S_PRE;
          when S_PRE =>
            estado <= S_IDLE;                       -- ciclo de precarga
          when S_REF_RAS =>
            ras_n    <= '1';
            ref_fila <= ref_fila + 1;
            refresco <= '1';
            estado   <= S_REF_PRE;
          when S_REF_PRE =>
            estado <= S_IDLE;
        end case;
      end if;
    end if;
  end process;
end architecture rtl;
