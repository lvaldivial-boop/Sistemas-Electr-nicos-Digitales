-- ==========================================================================
--  registro_instruccion.vhd
--  Registro de instrucción y módulo "ExtendedInstruction" (B.3.2.1).
--  El código de operación se desplaza 4 bits a la izquierda para formar la
--  dirección del salto de transformación:  Am = opcode & "0000".
--
--  Extensión: si la instrucción anterior fue el prefijo $18 (página 2, para
--  las instrucciones del índice Y) Am se toma de la tabla MAPA_PAG2.
--  Como en el libro, Am se forma directamente con el dato del bus (el código
--  entra por el buffer de datos en el mismo estado fetch1).
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.microprograma_pkg.all;

entity registro_instruccion is
  port (
    clk      : in  std_logic;
    ce       : in  std_logic;
    rst      : in  std_logic;
    bus_bajo : in  std_logic_vector(7 downto 0);   -- parte baja del bus interno
    instr    : in  std_logic_vector(1 downto 0);   -- instrucción del secuenciador
    pag2_set : in  std_logic;                      -- campo PAG2 de la micropalabra
    am       : out std_logic_vector(11 downto 0);  -- dirección de transformación
    ir       : out std_logic_vector(7 downto 0);   -- último código leído
    pag2     : out std_logic
  );
end entity;

architecture rtl of registro_instruccion is
  signal ir_r   : std_logic_vector(7 downto 0) := (others => '0');
  signal pag2_r : std_logic := '0';
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        pag2_r <= '0';
      elsif ce = '1' then
        if instr = "10" then                       -- salto de transformación (CRI)
          ir_r <= bus_bajo;
        end if;
        if pag2_set = '1' then
          pag2_r <= '1';
        elsif instr = "10" then
          pag2_r <= '0';
        end if;
      end if;
    end if;
  end process;

  am   <= MAPA_PAG2(to_integer(unsigned(bus_bajo))) when pag2_r = '1'
          else bus_bajo & "0000";
  ir   <= ir_r;
  pag2 <= pag2_r;
end architecture;
