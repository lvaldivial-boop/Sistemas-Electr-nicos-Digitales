-- dram_top.vhd  (Z.3)  Cyclone V GX Starter Kit
-- La DRAM es el modelo dram_modelo, dentro del FPGA, con retencion de 1 s.
-- SW[0] = 1 activa el refresco. KEY[0] (activo en bajo) reinicia; al soltarlo
-- se escribe toda la memoria, se esperan 3 s y se lee.
-- SW[1] = 0: LEDR[7..0] = bytes erroneos (255 = todos);  SW[1] = 1: filas refrescadas.
-- LEDG[0] se enciende al terminar.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dram_top is
  port (
    CLOCK_50 : in  std_logic;
    KEY      : in  std_logic_vector(0 downto 0);
    SW       : in  std_logic_vector(1 downto 0);
    LEDR     : out std_logic_vector(7 downto 0);
    LEDG     : out std_logic_vector(0 downto 0)
  );
end entity dram_top;

architecture rtl of dram_top is
  signal rst_s1, rst : std_logic := '1';
  signal err : unsigned(8 downto 0);
  signal nref : unsigned(15 downto 0);
  signal fin : std_logic;
begin
  process (CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      rst_s1 <= not KEY(0);
      rst    <= rst_s1;
    end if;
  end process;

  u_prueba : entity work.prueba_dram
    generic map (T_RET  => 50_000_000,      -- 1 s de retencion
                 T_REF  => 2_000_000,       -- una fila cada 40 ms
                 ESPERA => 150_000_000)     -- 3 s sin accesos
    port map (clk => CLOCK_50, rst => rst, ref_en => SW(0),
              errores => err, refrescos => nref, listo => fin);

  LEDR <= std_logic_vector(nref(7 downto 0)) when SW(1) = '1' else
          x"FF" when err > 255 else
          std_logic_vector(err(7 downto 0));
  LEDG(0) <= fin;
end architecture rtl;
