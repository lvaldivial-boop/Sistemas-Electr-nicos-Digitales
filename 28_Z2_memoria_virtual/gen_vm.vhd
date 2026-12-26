-- gen_vm.vhd  (Z.2)
-- 256 lecturas virtuales con uno de cuatro patrones:
--   00 secuencial en 4 paginas:   v = 4*i            (cabe en los 4 marcos)
--   01 lazo sobre 8 paginas:      v = 32*i mod 2048  (no cabe: hiperpaginacion)
--   10 lazo sobre 3 paginas:      v = 16*i mod 768   (16 accesos seguidos por pagina)
--   11 salto entre 3 paginas:     v = (i mod 3)*256 + (i/3)  (cambia de pagina siempre)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gen_vm is
  port (
    clk    : in  std_logic;
    rst    : in  std_logic;
    patron : in  std_logic_vector(1 downto 0);
    req    : out std_logic;
    vaddr  : out std_logic_vector(11 downto 0);
    ack    : in  std_logic;
    listo  : out std_logic
  );
end entity gen_vm;

architecture rtl of gen_vm is
  signal i   : natural range 0 to 256 := 0;
  signal fin : std_logic := '0';
begin
  process (i, patron)
    variable v : natural range 0 to 4095;
  begin
    case patron is
      when "00"   => v := 4 * i mod 4096;
      when "01"   => v := (32 * i) mod 2048;
      when "10"   => v := (16 * i) mod 768;
      when others => v := (i mod 3) * 256 + (i / 3) mod 256;
    end case;
    vaddr <= std_logic_vector(to_unsigned(v, 12));
  end process;

  req   <= not fin;
  listo <= fin;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        i <= 0; fin <= '0';
      elsif fin = '0' and ack = '1' then
        if i = 255 then fin <= '1'; end if;
        if i < 256 then i <= i + 1; end if;
      end if;
    end if;
  end process;
end architecture rtl;
