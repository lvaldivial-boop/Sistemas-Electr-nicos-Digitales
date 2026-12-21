-- sram_ctrl.vhd : controlador de la SRAM externa IS61WV25616 (256K x 16, 3.3 V)
-- Reloj de 50 MHz (ciclo de 20 ns). CE_n, LB_n y UB_n se mantienen en '0'.
-- Escritura (3 ciclos tras la peticion): direccion y dato estables un ciclo,
--   WE_n en '0' un ciclo (20 ns), el dato se mantiene un ciclo mas y luego se libera.
-- Lectura: direccion y OE_n='0'; el dato se captura 40 ns despues (la SRAM
--   responde en 10 ns como maximo).
-- Interfaz: req (pulso de un ciclo) + we + addr + wdata. done (un ciclo) indica
--   fin; en lecturas rdata es valido cuando done = '1'.
library ieee;
use ieee.std_logic_1164.all;

entity sram_ctrl is
  port (
    clk       : in    std_logic;
    rst_n     : in    std_logic;
    req       : in    std_logic;
    we        : in    std_logic;
    addr      : in    std_logic_vector(17 downto 0);
    wdata     : in    std_logic_vector(15 downto 0);
    rdata     : out   std_logic_vector(15 downto 0);
    done      : out   std_logic;
    busy      : out   std_logic;
    sram_a    : out   std_logic_vector(17 downto 0);
    sram_d    : inout std_logic_vector(15 downto 0);
    sram_ce_n : out   std_logic;
    sram_oe_n : out   std_logic;
    sram_we_n : out   std_logic;
    sram_lb_n : out   std_logic;
    sram_ub_n : out   std_logic
  );
end entity;

architecture rtl of sram_ctrl is
  type state_t is (IDLE, W0, W1, W2, R0, R1);
  signal state : state_t := IDLE;
  signal a_r   : std_logic_vector(17 downto 0) := (others => '0');
  signal d_r   : std_logic_vector(15 downto 0) := (others => '0');
  signal d_en  : std_logic := '0';
  signal oe_r  : std_logic := '1';
  signal we_r  : std_logic := '1';
begin
  sram_a    <= a_r;
  sram_d    <= d_r when d_en = '1' else (others => 'Z');
  sram_ce_n <= '0';
  sram_lb_n <= '0';
  sram_ub_n <= '0';
  sram_oe_n <= oe_r;
  sram_we_n <= we_r;
  busy      <= '0' when state = IDLE else '1';

  process (clk)
  begin
    if rising_edge(clk) then
      done <= '0';
      if rst_n = '0' then
        state <= IDLE;
        d_en  <= '0';
        oe_r  <= '1';
        we_r  <= '1';
      else
        case state is
          when IDLE =>
            if req = '1' then
              a_r <= addr;
              if we = '1' then
                d_r   <= wdata;
                d_en  <= '1';
                state <= W0;
              else
                oe_r  <= '0';
                state <= R0;
              end if;
            end if;
          when W0 =>
            we_r  <= '0';
            state <= W1;
          when W1 =>
            we_r  <= '1';
            state <= W2;
          when W2 =>
            d_en  <= '0';
            done  <= '1';
            state <= IDLE;
          when R0 =>
            state <= R1;
          when R1 =>
            rdata <= sram_d;
            oe_r  <= '1';
            done  <= '1';
            state <= IDLE;
        end case;
      end if;
    end if;
  end process;
end architecture;
