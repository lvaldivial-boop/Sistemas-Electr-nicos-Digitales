-- ==========================================================================
--  secuenciador.vhd
--  Secuenciador de la unidad de control (B.3.2.2, Capítulo 4).
--
--      instr  00 Continúa                     P <- uPC
--             01 Salto condicional            P <- Liga si cc=0, si no uPC
--             10 Salto de transformación      P <- Am
--             11 Salto cond. a interrupción   P <- Av   si cc=0, si no uPC
--
--  'sig' es la dirección del estado siguiente (combinacional); se entrega a
--  la memoria de microprograma síncrona para que su salida corresponda
--  siempre al estado presente P (equivale al registro de la Figura 6.1).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity secuenciador is
  port (
    clk   : in  std_logic;
    ce    : in  std_logic;
    rst   : in  std_logic;
    instr : in  std_logic_vector(1 downto 0);
    cc    : in  std_logic;
    ap    : in  std_logic_vector(11 downto 0);   -- registro de liga
    am    : in  std_logic_vector(11 downto 0);   -- registro de instrucción
    av    : in  std_logic_vector(11 downto 0);   -- unidad de interrupciones
    p     : out std_logic_vector(11 downto 0);   -- estado presente
    sig   : out std_logic_vector(11 downto 0)    -- estado siguiente
  );
end entity;

architecture rtl of secuenciador is
  signal p_r   : std_logic_vector(11 downto 0) := (others => '0');
  signal upc   : std_logic_vector(11 downto 0);
  signal sig_i : std_logic_vector(11 downto 0);
begin
  upc <= std_logic_vector(unsigned(p_r) + 1);

  process (rst, instr, cc, ap, am, av, upc)
  begin
    if rst = '1' then
      sig_i <= (others => '0');
    else
      case instr is
        when "00"   => sig_i <= upc;
        when "01"   => if cc = '0' then sig_i <= ap; else sig_i <= upc; end if;
        when "10"   => sig_i <= am;
        when others => if cc = '0' then sig_i <= av; else sig_i <= upc; end if;
      end case;
    end if;
  end process;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' or ce = '1' then
        p_r <= sig_i;
      end if;
    end if;
  end process;

  p   <= p_r;
  sig <= sig_i;
end architecture;
