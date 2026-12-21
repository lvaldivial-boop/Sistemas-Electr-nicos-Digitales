-- ==========================================================================
--  control_reloj.vhd
--  Genera la habilitación de reloj 'ce' de la computadora a partir de los
--  50 MHz de la tarjeta.  Tres modos (se cambian con el botón 'modo'):
--     00 RÁPIDO : un microciclo cada DIV_RAPIDO ciclos de reloj
--     01 LENTO  : un microciclo cada DIV_LENTO ciclos (para ver el display)
--     10 PASO   : cada pulso de 'paso' ejecuta UNA instrucción completa
--                 (hasta que el secuenciador vuelve al estado fetch1)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity control_reloj is
  generic (
    DIV_RAPIDO : integer := 2;          -- 50 MHz / 2 = 25 M microciclos/s
    DIV_LENTO  : integer := 5000000     -- 10 microciclos/s
  );
  port (
    clk       : in  std_logic;
    rst       : in  std_logic;
    modo_btn  : in  std_logic;          -- pulso
    paso_btn  : in  std_logic;          -- pulso
    fin_instr : in  std_logic;
    ce        : out std_logic;
    modo      : out std_logic_vector(1 downto 0)
  );
end entity;

architecture rtl of control_reloj is
  signal m         : std_logic_vector(1 downto 0) := "00";
  signal cuenta    : integer range 0 to DIV_LENTO := 0;
  signal limite    : integer range 0 to DIV_LENTO;
  signal tic       : std_logic;
  signal ce_r      : std_logic := '0';
  signal corriendo : std_logic := '0';
  signal primero   : std_logic := '0';
begin
  limite <= DIV_LENTO - 1 when m = "01" else DIV_RAPIDO - 1;
  tic    <= '1' when cuenta >= limite else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      ce_r <= '0';
      if tic = '1' then
        cuenta <= 0;
      else
        cuenta <= cuenta + 1;
      end if;

      if modo_btn = '1' then
        case m is
          when "00"   => m <= "01";
          when "01"   => m <= "10";
          when others => m <= "00";
        end case;
        corriendo <= '0';
      end if;

      case m is
        when "10" =>
          if paso_btn = '1' then
            corriendo <= '1';
            primero   <= '1';
          elsif corriendo = '1' and tic = '1' then
            if fin_instr = '1' and primero = '0' then
              corriendo <= '0';                 -- terminó la instrucción
            else
              ce_r    <= '1';
              primero <= '0';
            end if;
          end if;
        when others =>
          ce_r <= tic;
      end case;

      if rst = '1' then
        corriendo <= '0';
      end if;
    end if;
  end process;

  ce   <= ce_r;
  modo <= m;
end architecture;
