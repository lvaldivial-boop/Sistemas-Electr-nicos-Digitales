-- ttl_memorias.vhd : modelos de memorias.
--   ttl74189  : RAM 16 x 4 con salidas invertidas de tres estados (74LS189);
--               con OC = true se comporta como el 74LS289 (colector abierto).
--   eeprom28c : EEPROM paralela 28C16 (2 K x 8) o 28C256 (32 K x 8), con ciclo
--               de escritura controlado por WE y sondeo de datos en I/O7.
-- Necesita mem_pkg.vhd y eeprom_contenido.vhd (en este orden) compilados antes.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 74LS189 / 74LS289: RAM de 16 palabras de 4 bits.
--   cs_n = 0 y we_n = 0 -> escribe d en la direccion a; salidas apagadas.
--   cs_n = 0 y we_n = 1 -> lee: salidas = COMPLEMENTO del dato guardado.
--   cs_n = 1            -> salidas apagadas.
-- Por eso en la computadora de 8 bits se pone un 74LS04 despues de la RAM.
-- 74LS289 (OC = true): un bit en 0 jala la linea a 0; un bit en 1 queda
-- abierto y la resistencia de pull-up lo lleva a 1. En q_val se entrega ya
-- el valor con pull-up.
entity ttl74189 is
  generic (OC : boolean := false);
  port (clk   : in  std_logic;
        a     : in  std_logic_vector(3 downto 0);
        d     : in  std_logic_vector(3 downto 0);
        cs_n  : in  std_logic;
        we_n  : in  std_logic;
        o     : out std_logic_vector(3 downto 0);   -- con 'Z' (para simular)
        o_val : out std_logic_vector(3 downto 0);   -- valor en las patitas
        o_oe  : out std_logic);                     -- 1 = lectura activa
end entity;

architecture rtl of ttl74189 is
  type ram_t is array (0 to 15) of std_logic_vector(3 downto 0);
  signal ram  : ram_t := (others => (others => '0'));
  signal leer : std_logic;
  signal dato : std_logic_vector(3 downto 0);
begin
  -- Escritura sincrona al reloj del sistema mientras dure el pulso de WE.
  process(clk)
  begin
    if rising_edge(clk) then
      if cs_n = '0' and we_n = '0' then
        ram(to_integer(unsigned(a))) <= d;
      end if;
    end if;
  end process;

  leer <= '1' when cs_n = '0' and we_n = '1' else '0';
  dato <= not ram(to_integer(unsigned(a)));      -- lectura asincrona, invertida

  g_ts : if not OC generate
    o     <= dato when leer = '1' else (others => 'Z');
    o_val <= dato;
  end generate;

  g_oc : if OC generate
    g_bit : for i in 0 to 3 generate
      o(i) <= '0' when leer = '1' and dato(i) = '0' else 'Z';
    end generate;
    o_val <= dato when leer = '1' else (others => '1');   -- con pull-up
  end generate;

  o_oe <= leer;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.mem_pkg.all;
use work.eeprom_contenido_pkg.all;

-- EEPROM 28C16 / 28C256.
--   Lectura: ce_n = 0, oe_n = 0, we_n = 1 -> d_oe = 1 y d_out = dato.
--   Escritura controlada por WE: la direccion se captura en el flanco de bajada
--   de we_n y el dato en el de subida (con ce_n = 0 y oe_n = 1). Despues el
--   chip queda ocupado T_WC ciclos de clk (tWC de la hoja de datos). Mientras
--   esta ocupado ignora otras escrituras y, si se lee, entrega el ultimo dato
--   escrito con el bit 7 invertido (sondeo de datos, "DATA polling").
--   ADDR_BITS = 11 -> 28C16; ADDR_BITS = 15 -> 28C256.
-- El contenido inicial sale del paquete eeprom_contenido_pkg, que genera el
-- script herramientas/gen_eeprom.py.
entity eeprom28c is
  generic (ADDR_BITS : natural := EEPROM_BITS;
           T_WC      : natural := 50_000);         -- 1 ms a 50 MHz
  port (clk   : in  std_logic;
        a     : in  std_logic_vector(ADDR_BITS-1 downto 0);
        d_in  : in  std_logic_vector(7 downto 0);
        ce_n  : in  std_logic;
        oe_n  : in  std_logic;
        we_n  : in  std_logic;
        d_out : out std_logic_vector(7 downto 0);
        d_oe  : out std_logic;                      -- 1 = la EEPROM maneja el bus
        listo : out std_logic);                     -- 0 durante tWC (solo para observar)
end entity;

architecture rtl of eeprom28c is
  function cargar(c : byte_array) return byte_array is
    variable m : byte_array(0 to 2**ADDR_BITS - 1) := (others => x"FF");
  begin
    for i in 0 to 2**ADDR_BITS - 1 loop
      if i <= c'high then
        m(i) := c(i);
      end if;
    end loop;
    return m;
  end function;

  signal mem      : byte_array(0 to 2**ADDR_BITS - 1) := cargar(EEPROM_INIT);
  signal leido    : std_logic_vector(7 downto 0) := (others => '1');
  signal we_ant   : std_logic := '1';
  signal a_lat    : std_logic_vector(ADDR_BITS-1 downto 0) := (others => '0');
  signal ultimo   : std_logic_vector(7 downto 0) := (others => '0');
  signal ocupado  : natural range 0 to T_WC := 0;
  signal ce_ok    : std_logic;
begin
  ce_ok <= '1' when ce_n = '0' and oe_n = '1' else '0';

  process(clk)
  begin
    if rising_edge(clk) then
      we_ant <= we_n;
      leido  <= mem(to_integer(unsigned(a)));        -- lectura sincrona (BRAM)

      if ocupado /= 0 then
        ocupado <= ocupado - 1;
      elsif ce_ok = '1' then
        if we_ant = '1' and we_n = '0' then          -- bajada de WE: direccion
          a_lat <= a;
        elsif we_ant = '0' and we_n = '1' then       -- subida de WE: dato
          mem(to_integer(unsigned(a_lat))) <= d_in;
          ultimo  <= d_in;
          ocupado <= T_WC;
        end if;
      end if;
    end if;
  end process;

  d_out <= (not ultimo(7)) & ultimo(6 downto 0) when ocupado /= 0 else leido;
  d_oe  <= '1' when ce_n = '0' and oe_n = '0' and we_n = '1' else '0';
  listo <= '1' when ocupado = 0 else '0';
end architecture;
