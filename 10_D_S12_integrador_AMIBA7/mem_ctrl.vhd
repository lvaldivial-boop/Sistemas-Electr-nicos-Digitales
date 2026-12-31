-- mem_ctrl.vhd : memoria de 64K x 16 (1 Mbit) en bloques BRAM de la Spartan-7.
-- Sustituye al sram_ctrl de la Cyclone V (la AMIBA 7 no tiene SRAM externa) y conserva la MISMA
-- interfaz: req (pulso) + we + addr + wdata; done (un ciclo) al terminar; rdata valido con done.
-- Solo se usan addr(15 downto 0); addr(17 downto 16) se ignoran (alias).
-- Escritura: 2 ciclos tras req.  Lectura: 3 ciclos tras req (lectura sincrona de BRAM).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity mem_ctrl is
  port (
    clk   : in  std_logic;
    rst_n : in  std_logic;
    req   : in  std_logic;
    we    : in  std_logic;
    addr  : in  std_logic_vector(17 downto 0);
    wdata : in  std_logic_vector(15 downto 0);
    rdata : out std_logic_vector(15 downto 0);
    done  : out std_logic;
    busy  : out std_logic
  );
end entity;

architecture rtl of mem_ctrl is
  type ram_t is array (0 to 65535) of std_logic_vector(15 downto 0);
  signal ram : ram_t := (others => (others => '0'));
  attribute ram_style : string;
  attribute ram_style of ram : signal is "block";

  type state_t is (IDLE, ACC, FIN);
  signal state : state_t := IDLE;
  signal a_r   : unsigned(15 downto 0) := (others => '0');
  signal d_r   : std_logic_vector(15 downto 0) := (others => '0');
  signal we_r  : std_logic := '0';
  signal q     : std_logic_vector(15 downto 0) := (others => '0');
  signal wen   : std_logic;
begin
  busy <= '0' when state = IDLE else '1';
  wen  <= '1' when (state = ACC and we_r = '1') else '0';

  -- puerto BRAM (escritura con lectura sincrona; plantilla de inferencia de Vivado)
  process (clk)
  begin
    if rising_edge(clk) then
      if wen = '1' then
        ram(to_integer(a_r)) <= d_r;
      end if;
      q <= ram(to_integer(a_r));
    end if;
  end process;

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';
      if rst_n = '0' then
        state <= IDLE;
      else
        case state is
          when IDLE =>
            if req = '1' then
              a_r   <= unsigned(addr(15 downto 0));
              d_r   <= wdata;
              we_r  <= we;
              state <= ACC;
            end if;
          when ACC =>                          -- la BRAM escribe / presenta el dato
            if we_r = '1' then
              done  <= '1';
              state <= IDLE;
            else
              state <= FIN;
            end if;
          when FIN =>                          -- q ya tiene el dato leido
            rdata <= q;
            done  <= '1';
            state <= IDLE;
        end case;
      end if;
    end if;
  end process;
end architecture;
