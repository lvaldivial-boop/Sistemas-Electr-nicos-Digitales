-- ttl_flipflops.vhd : modelos de los flip-flops 74LS74 (D) y 74LS76 (J-K).
--
-- Regla de emulacion usada en toda la biblioteca:
--   Dentro del FPGA todo el diseno usa un solo reloj, clk (50 MHz). La patita
--   de reloj del chip (cp) es una senal comun que viene de un boton, del 555
--   emulado o de otro chip. El modelo muestrea cp con clk y actua en el flanco
--   activo de cp (subida en el 7474, bajada en el 74LS76). Asi el circuito se
--   comporta como el chip y la sintesis sigue siendo sincrona y sin relojes
--   derivados. cp debe ser sincrona a clk (lo es si viene de otro modelo de esta
--   biblioteca o del antirrebote de la envoltura de la tarjeta).
--   Las entradas asincronas (PRE, CLR) se evaluan en cada ciclo de clk, con
--   20 ns de resolucion, mucho menos que el tiempo de un boton o del 555.
library ieee;
use ieee.std_logic_1164.all;

-- 74LS74: dos flip-flops D, disparo por flanco de subida, PRE y CLR activos en bajo.
-- Con PRE = CLR = 0 las dos salidas valen 1, como en la tabla de funcion del chip.
entity ttl7474 is
  port (clk   : in  std_logic;                     -- reloj del sistema (50 MHz)
        d     : in  std_logic_vector(1 downto 0);
        cp    : in  std_logic_vector(1 downto 0);  -- patitas de reloj del chip
        pre_n : in  std_logic_vector(1 downto 0);
        clr_n : in  std_logic_vector(1 downto 0);
        q     : out std_logic_vector(1 downto 0);
        qn    : out std_logic_vector(1 downto 0));
end entity;

architecture rtl of ttl7474 is
  signal s     : std_logic_vector(1 downto 0) := "00";
  signal cp_ant : std_logic_vector(1 downto 0) := "00";
begin
  process(clk)
  begin
    if rising_edge(clk) then
      cp_ant <= cp;
      for i in 0 to 1 loop
        if clr_n(i) = '0' and pre_n(i) = '1' then
          s(i) <= '0';
        elsif pre_n(i) = '0' and clr_n(i) = '1' then
          s(i) <= '1';
        elsif pre_n(i) = '1' and clr_n(i) = '1' and cp(i) = '1' and cp_ant(i) = '0' then
          s(i) <= d(i);
        end if;
      end loop;
    end if;
  end process;

  g_sal : for i in 0 to 1 generate
    q(i)  <= '1' when pre_n(i) = '0' else
             '0' when clr_n(i) = '0' else s(i);
    qn(i) <= '1' when clr_n(i) = '0' else
             '0' when pre_n(i) = '0' else not s(i);
  end generate;
end architecture;

library ieee;
use ieee.std_logic_1164.all;

-- 74LS76: dos flip-flops J-K, disparo por flanco de BAJADA, PRE y CLR activos en bajo.
--   J K | Q siguiente
--   0 0 | Q (sin cambio)
--   0 1 | 0
--   1 0 | 1
--   1 1 | not Q (cambia)
entity ttl7476 is
  port (clk   : in  std_logic;
        j, k  : in  std_logic_vector(1 downto 0);
        cp    : in  std_logic_vector(1 downto 0);
        pre_n : in  std_logic_vector(1 downto 0);
        clr_n : in  std_logic_vector(1 downto 0);
        q     : out std_logic_vector(1 downto 0);
        qn    : out std_logic_vector(1 downto 0));
end entity;

architecture rtl of ttl7476 is
  signal s      : std_logic_vector(1 downto 0) := "00";
  signal cp_ant : std_logic_vector(1 downto 0) := "00";
begin
  process(clk)
    variable jk : std_logic_vector(1 downto 0);
  begin
    if rising_edge(clk) then
      cp_ant <= cp;
      for i in 0 to 1 loop
        jk := j(i) & k(i);
        if clr_n(i) = '0' and pre_n(i) = '1' then
          s(i) <= '0';
        elsif pre_n(i) = '0' and clr_n(i) = '1' then
          s(i) <= '1';
        elsif pre_n(i) = '1' and clr_n(i) = '1' and cp(i) = '0' and cp_ant(i) = '1' then
          case jk is
            when "01"   => s(i) <= '0';
            when "10"   => s(i) <= '1';
            when "11"   => s(i) <= not s(i);
            when others => null;
          end case;
        end if;
      end loop;
    end if;
  end process;

  g_sal : for i in 0 to 1 generate
    q(i)  <= '1' when pre_n(i) = '0' else
             '0' when clr_n(i) = '0' else s(i);
    qn(i) <= '1' when clr_n(i) = '0' else
             '0' when pre_n(i) = '0' else not s(i);
  end generate;
end architecture;
