-- ==========================================================================
--  registro_estados.vhd
--  Registro de estados o banderas (CCR), Sección 5.6 y B.2.3.
--      bit 7 S | 6 X | 5 H | 4 I | 3 N | 2 Z | 1 V | 0 C
--
--  Fuentes de cada bandera (campos FC, FV, FZ, FN de 3 bits):
--      0 mantiene   1 '0'   2 '1'   3 bandera de la UPA
--      4 bit correspondiente del bus de datos (C:0 V:1 Z:2 N:3)
--      FC=5 : C <- bus(7)          (MUL)
--      FZ=5 : Z <- (bus16 = 0)     FZ=6 : Z <- (bus8 = 0)
--      FN=5 : N <- bus(15)         FN=6 : N <- bus(7)
--      FV=5 : V <- N xor C (valores actuales)
--  Campos FH, FI, FX, FS de 2 bits:
--      FH: 0 mantiene, 1 H de la UPA, 2 bus(5)
--      FI/FX/FS: 0 mantiene, 1 '0', 2 '1', 3 bit del bus (4, 6, 7)
--      (X sólo puede borrarse desde el bus, como en el 68HC11)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;

entity registro_estados is
  port (
    clk    : in  std_logic;
    ce     : in  std_logic;
    fc, fv, fz, fn : in std_logic_vector(2 downto 0);
    fh, fi, fx, fs : in std_logic_vector(1 downto 0);
    -- banderas de la UPA
    h_upa, n_upa, z_upa, v_upa, c_upa : in std_logic;
    bus_in : in  std_logic_vector(15 downto 0);
    ccr    : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of registro_estados is
  -- valores iniciales: I, X y S en '1' (el microprograma de reset también
  -- los pone en '1')
  signal c, v, z, n, h : std_logic := '0';
  signal i, x, s       : std_logic := '1';
  signal z16, z8 : std_logic;
begin
  z16 <= '1' when bus_in = x"0000" else '0';
  z8  <= '1' when bus_in(7 downto 0) = x"00" else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      if ce = '1' then
        case fc is
          when "001" => c <= '0';
          when "010" => c <= '1';
          when "011" => c <= c_upa;
          when "100" => c <= bus_in(0);
          when "101" => c <= bus_in(7);
          when others => null;
        end case;
        case fv is
          when "001" => v <= '0';
          when "010" => v <= '1';
          when "011" => v <= v_upa;
          when "100" => v <= bus_in(1);
          when "101" => v <= n xor c;             -- LSRD / ASLD
          when others => null;
        end case;
        case fz is
          when "001" => z <= '0';
          when "010" => z <= '1';
          when "011" => z <= z_upa;
          when "100" => z <= bus_in(2);
          when "101" => z <= z16;
          when "110" => z <= z8;
          when others => null;
        end case;
        case fn is
          when "001" => n <= '0';
          when "010" => n <= '1';
          when "011" => n <= n_upa;
          when "100" => n <= bus_in(3);
          when "101" => n <= bus_in(15);
          when "110" => n <= bus_in(7);
          when others => null;
        end case;
        case fh is
          when "01"   => h <= h_upa;
          when "10"   => h <= bus_in(5);
          when others => null;
        end case;
        case fi is
          when "01"   => i <= '0';
          when "10"   => i <= '1';
          when "11"   => i <= bus_in(4);
          when others => null;
        end case;
        case fx is
          when "01"   => x <= '0';
          when "10"   => x <= '1';
          when "11"   => x <= bus_in(6) and x;
          when others => null;
        end case;
        case fs is
          when "01"   => s <= '0';
          when "10"   => s <= '1';
          when "11"   => s <= bus_in(7);
          when others => null;
        end case;
      end if;
    end if;
  end process;

  ccr <= s & x & h & i & n & z & v & c;
end architecture;
