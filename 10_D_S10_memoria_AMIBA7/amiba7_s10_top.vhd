-- amiba7_s10_top.vhd : SESION 10 (memoria) en la AMIBA 7. La AMIBA 7 no tiene SRAM externa:
-- se prueba una memoria de 64K x 16 construida con BRAM interna (mem_ctrl), con la misma interfaz
-- req/we/addr/wdata/rdata/done que el controlador de la SRAM de la Cyclone V.
-- PB1 = reset   PB2 = inicia la prueba automatica   PB3 = escribe (modo manual)   PB4 = lee (manual)
-- SW[7] = modo (0 = automatico, 1 = manual)   SW[6] = inyectar falla (en modo automatico)
-- SW[1:0] = patron: 00 direccion, 01 direccion negada, 10 alterna 5555/AAAA, 11 pseudoaleatorio
-- Modo manual: direccion = SW[3:0], dato = "101010" & {SW6,0,0,SW5,SW4} & su complemento.
-- LED0 = ejecutando, LED1 = PASS, LED2 = FAIL, LED[7:3] = errores (5 bits bajos) / dato leido (manual).
library ieee;
use ieee.std_logic_1164.all;

entity amiba7_s10_top is
  port (
    CLK50 : in  std_logic;
    PB    : in  std_logic_vector(4 downto 0);
    SW    : in  std_logic_vector(7 downto 0);
    LED   : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of amiba7_s10_top is
  signal key  : std_logic_vector(3 downto 0);
  signal sw10 : std_logic_vector(9 downto 0);
  signal ledr : std_logic_vector(9 downto 0);
  signal ledg : std_logic_vector(2 downto 0);
begin
  key  <= not PB(3 downto 0);
  sw10 <= SW(7) & SW(6) & "00" & SW(5 downto 0);

  u : entity work.mem_test
    port map (CLOCK_50 => CLK50, KEY => key, SW => sw10, LEDR => ledr, LEDG => ledg);

  LED <= ledr(4 downto 0) & ledg(2) & ledg(1) & ledg(0);
end architecture;
