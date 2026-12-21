-- RAM de doble puerto simple (un puerto escribe, otro lee) con la plantilla
-- que XST reconoce como Block RAM: escritura y lectura sincronas en procesos
-- separados, cada una con su propio enable.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ram_sdp is
  generic (
    AW : integer := 15;   -- bits de direccion
    DW : integer := 8     -- bits de dato
  );
  port (
    clk   : in  std_logic;
    we    : in  std_logic;
    waddr : in  std_logic_vector(AW-1 downto 0);
    din   : in  std_logic_vector(DW-1 downto 0);
    re    : in  std_logic;
    raddr : in  std_logic_vector(AW-1 downto 0);
    dout  : out std_logic_vector(DW-1 downto 0)
  );
end entity;

architecture rtl of ram_sdp is
  type mem_t is array (0 to 2**AW-1) of std_logic_vector(DW-1 downto 0);
  signal mem : mem_t := (others => (others => '0'));
  attribute ram_style : string;
  attribute ram_style of mem : signal is "block";
begin
  process (clk) begin
    if rising_edge(clk) then
      if we = '1' then
        mem(to_integer(unsigned(waddr))) <= din;
      end if;
    end if;
  end process;

  process (clk) begin
    if rising_edge(clk) then
      if re = '1' then
        dout <= mem(to_integer(unsigned(raddr)));
      end if;
    end if;
  end process;
end architecture;
