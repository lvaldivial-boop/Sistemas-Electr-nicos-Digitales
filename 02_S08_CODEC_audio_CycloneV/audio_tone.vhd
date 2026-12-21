-- audio_tone.vhd : top-level. Genera un tono senoidal por la salida de audio.
--   SW[1:0] nota: 00 = 262 Hz (do), 01 = 330 Hz (mi), 10 = 392 Hz (sol), 11 = 440 Hz (la)
--   SW[2]   sube una octava     SW[3] silencio     KEY[0] reset (activo en bajo)
--   LEDG[0] CODEC configurado   LEDG[1] error: el CODEC no respondio ACK por I2C
-- MCLK = 50 MHz / 4 = 12.5 MHz (sin PLL) -> fs = MCLK / 256 = 48828.125 Hz
-- f_salida = paso * fs / 65536 = paso * 0.745058 Hz
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity audio_tone is
  port (
    CLOCK_50    : in    std_logic;
    KEY         : in    std_logic_vector(0 downto 0);
    SW          : in    std_logic_vector(3 downto 0);
    AUD_XCK     : out   std_logic;
    AUD_BCLK    : in    std_logic;
    AUD_DACLRCK : in    std_logic;
    AUD_DACDAT  : out   std_logic;
    I2C_SCL     : out   std_logic;
    I2C_SDA     : inout std_logic;
    LEDR        : out   std_logic_vector(3 downto 0);
    LEDG        : out   std_logic_vector(1 downto 0)
  );
end entity;

architecture rtl of audio_tone is
  signal div      : unsigned(1 downto 0) := (others => '0');
  signal cfg_done : std_logic;
  signal cfg_err  : std_logic;
  signal phase    : unsigned(15 downto 0) := (others => '0');
  signal step     : unsigned(15 downto 0);
  signal tick     : std_logic;
  signal rom_q    : signed(15 downto 0);
  signal sample   : signed(15 downto 0);
begin
  -- reloj maestro del CODEC: 50 MHz / 4
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      div <= div + 1;
    end if;
  end process;
  AUD_XCK <= div(1);

  u_cfg : entity work.codec_cfg
    port map (clk => CLOCK_50, rst_n => KEY(0), scl => I2C_SCL, sda => I2C_SDA,
              done => cfg_done, ack_err => cfg_err);

  -- paso del acumulador de fase (fs = 48828.125 Hz)
  process(SW)
    variable s : unsigned(15 downto 0);
  begin
    case SW(1 downto 0) is
      when "00"   => s := to_unsigned(352, 16);   -- 262.3 Hz
      when "01"   => s := to_unsigned(443, 16);   -- 330.1 Hz
      when "10"   => s := to_unsigned(526, 16);   -- 391.9 Hz
      when others => s := to_unsigned(591, 16);   -- 440.3 Hz
    end case;
    if SW(2) = '1' then
      s := shift_left(s, 1);                      -- una octava arriba
    end if;
    step <= s;
  end process;

  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      if KEY(0) = '0' then
        phase <= (others => '0');
      elsif tick = '1' then
        phase <= phase + step;
      end if;
    end if;
  end process;

  u_rom : entity work.sine_rom
    port map (addr => phase(15 downto 10), q => rom_q);

  sample <= (others => '0') when SW(3) = '1' else rom_q;

  u_i2s : entity work.i2s_tx
    port map (clk => CLOCK_50, rst_n => KEY(0), bclk => AUD_BCLK, lrck => AUD_DACLRCK,
              sample => sample, frame_tick => tick, dacdat => AUD_DACDAT);

  LEDR    <= SW;
  LEDG(0) <= cfg_done;
  LEDG(1) <= cfg_err;
end architecture;
