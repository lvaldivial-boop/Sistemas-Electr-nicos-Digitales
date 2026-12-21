-- ne555.vhd : temporizador 555 emulado en sus tres configuraciones.
--
-- El 555 real compara el voltaje de un capacitor con 1/3 y 2/3 de Vcc. Aqui no
-- se simula el voltaje: se calcula cuanto tarda en cruzar los umbrales con las
-- formulas de la hoja de datos y se cuenta ese tiempo con el reloj de 50 MHz.
--   Astable:     t_alto = ln2 (R1 + R2) C     t_bajo = ln2 R2 C
--                (el primer pulso despues del reset dura ln3 (R1 + R2) C,
--                 porque el capacitor arranca descargado, desde 0 V)
--   Monoestable: T = ln3 R C  (= 1.1 R C)
--   Biestable:   sin RC; TRIG en bajo pone la salida en 1 y THR en alto
--                (o RESET en bajo) la pone en 0.
-- R se da en ohms (puede cambiar en funcionamiento, como un potenciometro) y C
-- en nanofaradios (fijo, generic). Ciclos = R * C * factor; el factor se pasa a
-- punto fijo con 16 bits de fraccion.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package ne555_pkg is
  -- factor * 2^16 para convertir R[ohm] * C[nF] en ciclos de reloj
  function k16(f_ln : real; clk_hz : natural) return natural;
  function ciclos(r : unsigned(19 downto 0); k : natural) return unsigned;
end package;

package body ne555_pkg is
  function k16(f_ln : real; clk_hz : natural) return natural is
  begin
    return natural(f_ln * real(clk_hz) * 1.0e-9 * 65536.0);
  end function;

  -- (r * k) >> 16, resultado de 32 bits
  function ciclos(r : unsigned(19 downto 0); k : natural) return unsigned is
    variable p : unsigned(47 downto 0);
  begin
    p := resize(r, 20) * to_unsigned(k, 28);
    return p(47 downto 16);
  end function;
end package body;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.ne555_pkg.all;

-- 555 astable. reset_n (patita 4) en bajo detiene la oscilacion con la salida
-- en 0; es lo que usa la senal HLT del modulo de reloj.
entity ne555_astable is
  generic (CLK_HZ : natural := 50_000_000;
           C_NF   : natural := 1000);              -- 1 uF
  port (clk     : in  std_logic;
        reset_n : in  std_logic;
        r1      : in  unsigned(19 downto 0);       -- ohms
        r2      : in  unsigned(19 downto 0);       -- ohms
        q       : out std_logic);
end entity;

architecture rtl of ne555_astable is
  constant K_LN2 : natural := k16(0.6931472, CLK_HZ) * C_NF;
  constant K_LN3 : natural := k16(1.0986123, CLK_HZ) * C_NF;
  signal t_alto, t_bajo, t_ini : unsigned(31 downto 0) := (others => '0');
  signal cnt     : unsigned(31 downto 0) := (others => '0');
  signal sal     : std_logic := '0';
  signal primero : std_logic := '1';
begin
  -- tiempos calculados con los valores actuales de R (un ciclo de retardo)
  process(clk)
  begin
    if rising_edge(clk) then
      t_alto <= ciclos(r1 + r2, K_LN2);
      t_bajo <= ciclos(r2, K_LN2);
      t_ini  <= ciclos(r1 + r2, K_LN3);
    end if;
  end process;

  process(clk)
  begin
    if rising_edge(clk) then
      if reset_n = '0' then
        sal <= '0'; cnt <= (others => '0'); primero <= '1';
      elsif sal = '0' and primero = '1' then
        sal <= '1'; cnt <= (others => '0');         -- arranca: capacitor en 0 V
      elsif sal = '1' then
        if (primero = '1' and cnt >= t_ini) or (primero = '0' and cnt >= t_alto) then
          sal <= '0'; cnt <= (others => '0'); primero <= '0';
        else
          cnt <= cnt + 1;
        end if;
      else
        if cnt >= t_bajo then
          sal <= '1'; cnt <= (others => '0');
        else
          cnt <= cnt + 1;
        end if;
      end if;
    end if;
  end process;
  q <= sal;
end architecture;

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.ne555_pkg.all;

-- 555 monoestable: un flanco de bajada en trig_n produce un pulso de 1.1 R C.
-- Los disparos durante el pulso se ignoran; si trig_n sigue en bajo al terminar
-- el tiempo, la salida se queda en 1 hasta que se suelte (como el chip real).
-- Con el boton de "paso" elimina el rebote: un pulso por cada pulsacion.
entity ne555_mono is
  generic (CLK_HZ : natural := 50_000_000;
           C_NF   : natural := 100);               -- 0.1 uF
  port (clk     : in  std_logic;
        reset_n : in  std_logic;
        trig_n  : in  std_logic;
        r       : in  unsigned(19 downto 0);       -- ohms
        q       : out std_logic);
end entity;

architecture rtl of ne555_mono is
  constant K_LN3 : natural := k16(1.0986123, CLK_HZ) * C_NF;
  signal t_pulso : unsigned(31 downto 0) := (others => '0');
  signal cnt     : unsigned(31 downto 0) := (others => '0');
  signal sal     : std_logic := '0';
  signal trig_ant : std_logic := '1';
begin
  process(clk)
  begin
    if rising_edge(clk) then
      t_pulso  <= ciclos(r, K_LN3);
      trig_ant <= trig_n;
      if reset_n = '0' then
        sal <= '0'; cnt <= (others => '0');
      elsif sal = '0' then
        if trig_ant = '1' and trig_n = '0' then
          sal <= '1'; cnt <= (others => '0');
        end if;
      else
        if cnt >= t_pulso then
          if trig_n = '1' then
            sal <= '0';
          end if;
        else
          cnt <= cnt + 1;
        end if;
      end if;
    end if;
  end process;
  q <= sal;
end architecture;

library ieee;
use ieee.std_logic_1164.all;

-- 555 biestable (flip-flop SR sin rebote): trig_n = 0 -> q = 1;
-- thr = 1 -> q = 0; reset_n = 0 -> q = 0 (domina sobre todo).
entity ne555_biestable is
  port (clk     : in  std_logic;
        reset_n : in  std_logic;
        trig_n  : in  std_logic;
        thr     : in  std_logic;
        q       : out std_logic);
end entity;

architecture rtl of ne555_biestable is
  signal sal : std_logic := '0';
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if reset_n = '0' then
        sal <= '0';
      elsif trig_n = '0' then
        sal <= '1';
      elsif thr = '1' then
        sal <= '0';
      end if;
    end if;
  end process;
  q <= sal;
end architecture;
