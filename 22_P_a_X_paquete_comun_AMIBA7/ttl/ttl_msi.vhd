-- ttl_msi.vhd : modelos de integracion media: 74LS157, 74LS161, 74LS173,
-- 74LS245 y 74LS283.
--
-- Salidas de tres estados. Cada chip con salidas de tres estados entrega dos
-- versiones de la misma salida:
--   * q (o b_out/a_out) con 'Z' cuando la salida esta deshabilitada. Sirve
--     para simular y ver el bus como en la protoboard.
--   * q_val y q_oe: el valor que pondria el chip y si lo esta poniendo. Con
--     estas dos senales se arma el bus con un multiplexor (bus_8.vhd), que es
--     lo que hay que hacer dentro del FPGA, donde no existen buffers de tres
--     estados internos.
-- Las salidas de tres estados que no se usan se dejan abiertas (open) en el
-- port map; la sintesis las elimina.
library ieee;
use ieee.std_logic_1164.all;

-- 74LS157: cuatro multiplexores 2 a 1 con seleccion comun.
--   g_n = 1 -> todas las salidas en 0.  sel = 0 -> y = a.  sel = 1 -> y = b.
entity ttl74157 is
  port (a, b : in  std_logic_vector(3 downto 0);
        sel  : in  std_logic;
        g_n  : in  std_logic;
        y    : out std_logic_vector(3 downto 0));
end entity;
architecture rtl of ttl74157 is
begin
  y <= (others => '0') when g_n = '1' else
       b when sel = '1' else a;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 74LS161: contador binario sincrono de 4 bits.
--   clr_n asincrono (activo en bajo), load_n sincrono, cuenta si ENP = ENT = 1.
--   RCO = ENT and (Q = 1111). Flanco de subida de cp.
entity ttl74161 is
  port (clk    : in  std_logic;
        cp     : in  std_logic;
        clr_n  : in  std_logic;
        load_n : in  std_logic;
        enp    : in  std_logic;
        ent    : in  std_logic;
        d      : in  std_logic_vector(3 downto 0);
        q      : out std_logic_vector(3 downto 0);
        rco    : out std_logic);
end entity;
architecture rtl of ttl74161 is
  signal cnt    : unsigned(3 downto 0) := (others => '0');
  signal cp_ant : std_logic := '0';
begin
  process(clk)
  begin
    if rising_edge(clk) then
      cp_ant <= cp;
      if clr_n = '0' then
        cnt <= (others => '0');
      elsif cp = '1' and cp_ant = '0' then
        if load_n = '0' then
          cnt <= unsigned(d);
        elsif enp = '1' and ent = '1' then
          cnt <= cnt + 1;
        end if;
      end if;
    end if;
  end process;
  q   <= std_logic_vector(cnt);
  rco <= '1' when ent = '1' and cnt = "1111" else '0';
end architecture;

library ieee;
use ieee.std_logic_1164.all;

-- 74LS173: registro de 4 bits tipo D con salidas de tres estados.
--   clr (activo en ALTO, asincrono) pone el registro en 0.
--   Carga en el flanco de subida de cp si g1_n = g2_n = 0.
--   Salidas habilitadas si m = n = 0; si no, alta impedancia.
entity ttl74173 is
  port (clk   : in  std_logic;
        cp    : in  std_logic;
        clr   : in  std_logic;
        g1_n  : in  std_logic;
        g2_n  : in  std_logic;
        m, n  : in  std_logic;
        d     : in  std_logic_vector(3 downto 0);
        q     : out std_logic_vector(3 downto 0);   -- con 'Z' (para simular)
        q_val : out std_logic_vector(3 downto 0);   -- contenido del registro
        q_oe  : out std_logic);                     -- 1 = el chip maneja el bus
end entity;
architecture rtl of ttl74173 is
  signal r      : std_logic_vector(3 downto 0) := (others => '0');
  signal cp_ant : std_logic := '0';
  signal oe     : std_logic;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      cp_ant <= cp;
      if clr = '1' then
        r <= (others => '0');
      elsif cp = '1' and cp_ant = '0' and g1_n = '0' and g2_n = '0' then
        r <= d;
      end if;
    end if;
  end process;
  oe    <= '1' when m = '0' and n = '0' else '0';
  q     <= r when oe = '1' else (others => 'Z');
  q_val <= r;
  q_oe  <= oe;
end architecture;

library ieee;
use ieee.std_logic_1164.all;

-- 74LS245: transceptor octal de tres estados.
--   oe_n = 1 -> ambos lados en alta impedancia.
--   oe_n = 0 y dir = 1 -> A hacia B.   oe_n = 0 y dir = 0 -> B hacia A.
-- Las patitas bidireccionales se separan en entrada y salida de cada lado.
entity ttl74245 is
  port (a_in  : in  std_logic_vector(7 downto 0);
        b_in  : in  std_logic_vector(7 downto 0);
        dir   : in  std_logic;
        oe_n  : in  std_logic;
        a_out : out std_logic_vector(7 downto 0);   -- con 'Z'
        b_out : out std_logic_vector(7 downto 0);   -- con 'Z'
        a_oe  : out std_logic;                      -- 1 = el chip maneja el lado A
        b_oe  : out std_logic);                     -- 1 = el chip maneja el lado B
end entity;
architecture rtl of ttl74245 is
  signal ab, ba : std_logic;
begin
  ab    <= '1' when oe_n = '0' and dir = '1' else '0';
  ba    <= '1' when oe_n = '0' and dir = '0' else '0';
  b_out <= a_in when ab = '1' else (others => 'Z');
  a_out <= b_in when ba = '1' else (others => 'Z');
  b_oe  <= ab;
  a_oe  <= ba;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

-- 74LS283: sumador binario completo de 4 bits con acarreo anticipado.
--   s = a + b + c0, c4 = acarreo de salida.
entity ttl74283 is
  port (a, b : in  std_logic_vector(3 downto 0);
        c0   : in  std_logic;
        s    : out std_logic_vector(3 downto 0);
        c4   : out std_logic);
end entity;
architecture rtl of ttl74283 is
  signal suma : unsigned(4 downto 0);
  signal cin  : unsigned(4 downto 0);
begin
  cin  <= "0000" & c0;
  suma <= ('0' & unsigned(a)) + ('0' & unsigned(b)) + cin;
  s    <= std_logic_vector(suma(3 downto 0));
  c4   <= suma(4);
end architecture;
