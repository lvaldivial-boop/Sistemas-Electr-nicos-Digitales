-- codec_cfg.vhd : envia al CODEC SSM2603 la tabla de registros por I2C.
-- Palabra de 16 bits = direccion de registro (7 bits) & dato (9 bits).
-- Direccion I2C de escritura: 0x34 (CSB = 0). done = '1' al terminar.
-- ack_err = '1' si algun byte no recibio ACK (CODEC no responde).
-- VALORES PROPUESTOS: verificalos contra la hoja de datos del SSM2603.
library ieee;
use ieee.std_logic_1164.all;

entity codec_cfg is
  port (
    clk     : in    std_logic;
    rst_n   : in    std_logic;
    scl     : out   std_logic;
    sda     : inout std_logic;
    done    : out   std_logic;
    ack_err : out   std_logic
  );
end entity;

architecture rtl of codec_cfg is
  constant N : integer := 11;
  type tbl_t is array (0 to N-1) of std_logic_vector(15 downto 0);
  constant TBL : tbl_t := (
    x"1E00",  -- R15 software reset
    x"0C00",  -- R6  power management: todo encendido
    x"0017",  -- R0  left ADC input volume
    x"0217",  -- R1  right ADC input volume
    x"0579",  -- R2  left DAC volume (0 dB)
    x"0779",  -- R3  right DAC volume (0 dB)
    x"0812",  -- R4  analog audio path: DAC a la salida, mic en mute
    x"0A00",  -- R5  digital audio path: sin mute
    x"0E42",  -- R7  interfaz digital: CODEC maestro, I2S, 16 bits
    x"1000",  -- R8  sampling rate: modo normal, 256 fs
    x"1201"   -- R9  activar interfaz digital
  );

  type state_t is (S_PWR, S_GO, S_B1, S_B0, S_GAP, S_DONE);
  signal state : state_t := S_PWR;
  signal idx   : integer range 0 to N-1 := 0;
  signal wcnt  : integer range 0 to 2000000 := 0;
  signal start : std_logic := '0';
  signal word  : std_logic_vector(15 downto 0) := (others => '0');
  signal busy  : std_logic;
begin
  u_i2c : entity work.i2c_wr
    port map (clk => clk, rst_n => rst_n, start => start,
              dev_addr => x"34", word => word,
              busy => busy, ack_err => ack_err, scl => scl, sda => sda);

  done <= '1' when state = S_DONE else '0';

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= S_PWR; idx <= 0; wcnt <= 0; start <= '0';
      else
        case state is
          when S_PWR =>                        -- esperar 20 ms tras el encendido
            if wcnt = 1000000 then
              wcnt <= 0; idx <= 0; state <= S_GO;
            else
              wcnt <= wcnt + 1;
            end if;
          when S_GO =>
            word  <= TBL(idx);
            start <= '1';
            state <= S_B1;
          when S_B1 =>
            start <= '0';
            if busy = '1' then state <= S_B0; end if;
          when S_B0 =>
            if busy = '0' then wcnt <= 0; state <= S_GAP; end if;
          when S_GAP =>                        -- pausa (mas larga tras el reset)
            if (idx = 0 and wcnt = 50000) or (idx /= 0 and wcnt = 5000) then
              wcnt <= 0;
              if idx = N-1 then
                state <= S_DONE;
              else
                idx <= idx + 1; state <= S_GO;
              end if;
            else
              wcnt <= wcnt + 1;
            end if;
          when S_DONE =>
            null;
        end case;
      end if;
    end if;
  end process;
end architecture;
