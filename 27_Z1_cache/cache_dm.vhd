-- cache_dm.vhd  (Z.1)
-- Cache de mapeo directo de solo lectura: 16 lineas de 4 bytes (64 bytes).
-- Direccion de 10 bits = etiqueta (9..6) | indice (5..2) | desplazamiento (1..0).
-- Acierto: 2 ciclos por acceso. Fallo: pide la linea a la memoria lenta,
-- la guarda y entrega el byte (LAT + 4 ciclos con la mem_lenta).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity cache_dm is
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    -- lado del procesador (o del generador de trazas)
    cpu_req   : in  std_logic;
    cpu_addr  : in  std_logic_vector(9 downto 0);
    cpu_ack   : out std_logic;
    cpu_data  : out std_logic_vector(7 downto 0);
    acierto   : out std_logic;                       -- pulso por acierto
    fallo     : out std_logic;                       -- pulso por fallo
    -- lado de la memoria principal
    mem_req   : out std_logic;
    mem_line  : out std_logic_vector(7 downto 0);
    mem_ack   : in  std_logic;
    mem_data  : in  std_logic_vector(31 downto 0)
  );
end entity cache_dm;

architecture rtl of cache_dm is
  type datos_t is array (0 to 15) of std_logic_vector(31 downto 0);
  type tags_t  is array (0 to 15) of std_logic_vector(3 downto 0);
  signal datos  : datos_t := (others => (others => '0'));
  signal tags   : tags_t  := (others => (others => '0'));
  signal valido : std_logic_vector(15 downto 0) := (others => '0');

  type estado_t is (S_IDLE, S_WAIT, S_ACK);
  signal estado : estado_t := S_IDLE;

  signal tag    : std_logic_vector(3 downto 0);
  signal idx    : integer range 0 to 15;
  signal desp   : integer range 0 to 3;

  function sel_byte(l : std_logic_vector(31 downto 0); d : integer) return std_logic_vector is
  begin
    return l(8*d + 7 downto 8*d);
  end function;
begin
  tag  <= cpu_addr(9 downto 6);
  idx  <= to_integer(unsigned(cpu_addr(5 downto 2)));
  desp <= to_integer(unsigned(cpu_addr(1 downto 0)));

  process (clk)
  begin
    if rising_edge(clk) then
      cpu_ack <= '0';
      acierto <= '0';
      fallo   <= '0';
      mem_req <= '0';
      if rst = '1' then
        valido <= (others => '0');
        estado <= S_IDLE;
      else
        case estado is
          when S_IDLE =>
            if cpu_req = '1' then
              if valido(idx) = '1' and tags(idx) = tag then     -- acierto
                cpu_data <= sel_byte(datos(idx), desp);
                cpu_ack  <= '1';
                acierto  <= '1';
                estado   <= S_ACK;
              else                                              -- fallo
                mem_req  <= '1';
                mem_line <= cpu_addr(9 downto 2);
                fallo    <= '1';
                estado   <= S_WAIT;
              end if;
            end if;
          when S_WAIT =>
            if mem_ack = '1' then
              datos(idx)  <= mem_data;
              tags(idx)   <= tag;
              valido(idx) <= '1';
              cpu_data    <= sel_byte(mem_data, desp);
              cpu_ack     <= '1';
              estado      <= S_ACK;
            end if;
          when S_ACK =>
            estado <= S_IDLE;
        end case;
      end if;
    end if;
  end process;
end architecture rtl;
