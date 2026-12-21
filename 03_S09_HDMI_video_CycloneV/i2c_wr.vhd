-- i2c_wr.vhd : maestro I2C de solo escritura (3 bytes: direccion, byte 1, byte 2)
-- SCL a 100 kHz con reloj de 50 MHz (TICK_DIV = 125 -> 4 ticks por periodo).
-- SDA es colector abierto ('0' o 'Z'); SCL se maneja en push-pull.
-- ack_err se queda en '1' si el esclavo no respondio ACK en algun byte.
library ieee;
use ieee.std_logic_1164.all;

entity i2c_wr is
  generic (TICK_DIV : integer := 125);
  port (
    clk      : in    std_logic;
    rst_n    : in    std_logic;
    start    : in    std_logic;                      -- pulso de 1 ciclo
    dev_addr : in    std_logic_vector(7 downto 0);   -- direccion con bit R/W en 0
    word     : in    std_logic_vector(15 downto 0);  -- byte 1 y byte 2
    busy     : out   std_logic;
    ack_err  : out   std_logic;
    scl      : out   std_logic;
    sda      : inout std_logic
  );
end entity;

architecture rtl of i2c_wr is
  type state_t is (IDLE, ST0, ST1, ST2, BITS, SP0, SP1, SP2, FIN);
  signal state    : state_t := IDLE;
  signal tick_cnt : integer range 0 to TICK_DIV-1 := 0;
  signal tick     : std_logic := '0';
  signal frame    : std_logic_vector(26 downto 0) := (others => '1');
  signal bitn     : integer range 0 to 26 := 0;
  signal ph       : integer range 0 to 3 := 0;
  signal scl_r    : std_logic := '1';
  signal sda_r    : std_logic := '1';
  signal busy_r   : std_logic := '0';
  signal err_r    : std_logic := '0';
begin
  scl     <= scl_r;
  sda     <= '0' when sda_r = '0' else 'Z';
  busy    <= busy_r;
  ack_err <= err_r;

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= IDLE; tick_cnt <= 0; tick <= '0';
        scl_r <= '1'; sda_r <= '1'; busy_r <= '0'; err_r <= '0';
        bitn <= 0; ph <= 0;
      else
        -- base de tiempo: un tick cada TICK_DIV ciclos
        if tick_cnt = TICK_DIV-1 then
          tick_cnt <= 0; tick <= '1';
        else
          tick_cnt <= tick_cnt + 1; tick <= '0';
        end if;

        if state = IDLE then
          if start = '1' then
            frame  <= dev_addr & '1' & word(15 downto 8) & '1' & word(7 downto 0) & '1';
            busy_r <= '1';
            state  <= ST0;
          end if;
        elsif tick = '1' then
          case state is
            when ST0 =>                              -- bus en reposo
              scl_r <= '1'; sda_r <= '1'; state <= ST1;
            when ST1 =>                              -- condicion START
              sda_r <= '0'; state <= ST2;
            when ST2 =>
              scl_r <= '0'; sda_r <= '0'; bitn <= 0; ph <= 0; state <= BITS;
            when BITS =>
              case ph is
                when 0 =>                            -- SCL bajo: poner el bit
                  scl_r <= '0'; sda_r <= frame(26 - bitn); ph <= 1;
                when 1 =>                            -- SCL alto
                  scl_r <= '1'; ph <= 2;
                when 2 =>                            -- SCL alto: muestrear ACK
                  if bitn = 8 or bitn = 17 or bitn = 26 then
                    if sda /= '0' then err_r <= '1'; end if;
                  end if;
                  ph <= 3;
                when others =>                       -- SCL bajo
                  scl_r <= '0'; ph <= 0;
                  if bitn = 26 then
                    state <= SP0;
                  else
                    bitn <= bitn + 1;
                  end if;
              end case;
            when SP0 =>
              scl_r <= '0'; sda_r <= '0'; state <= SP1;
            when SP1 =>
              scl_r <= '1'; state <= SP2;
            when SP2 =>                              -- condicion STOP
              sda_r <= '1'; state <= FIN;
            when FIN =>
              busy_r <= '0'; state <= IDLE;
            when others =>
              null;
          end case;
        end if;
      end if;
    end if;
  end process;
end architecture;
