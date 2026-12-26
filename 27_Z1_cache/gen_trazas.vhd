-- gen_trazas.vhd  (Z.1)
-- Genera 256 lecturas con uno de cuatro patrones y espera cada cpu_ack:
--   00 secuencial: a = i                  (256 bytes, sin reuso)
--   01 arreglo de 64 bytes cuatro veces:  a = i mod 64
--   10 paso de 64 bytes: a = 64*i mod 1024 (todas al mismo indice)
--   11 arreglo de 128 bytes dos veces:    a = i mod 128
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gen_trazas is
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    patron   : in  std_logic_vector(1 downto 0);
    cpu_req  : out std_logic;
    cpu_addr : out std_logic_vector(9 downto 0);
    cpu_ack  : in  std_logic;
    listo    : out std_logic
  );
end entity gen_trazas;

architecture rtl of gen_trazas is
  signal i   : unsigned(8 downto 0) := (others => '0');   -- 0..256
  signal fin : std_logic := '0';
begin
  process (i, patron)
    variable a : unsigned(9 downto 0);
  begin
    case patron is
      when "00"   => a := resize(i(7 downto 0), 10);
      when "01"   => a := resize(i(5 downto 0), 10);
      when "10"   => a := i(3 downto 0) & "000000";       -- 64*i mod 1024
      when others => a := resize(i(6 downto 0), 10);
    end case;
    cpu_addr <= std_logic_vector(a);
  end process;

  cpu_req <= not fin;
  listo   <= fin;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        i   <= (others => '0');
        fin <= '0';
      elsif fin = '0' and cpu_ack = '1' then
        if i = 255 then
          fin <= '1';
        end if;
        i <= i + 1;
      end if;
    end if;
  end process;
end architecture rtl;
