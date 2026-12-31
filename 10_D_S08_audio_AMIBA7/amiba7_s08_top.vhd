-- amiba7_s08_top.vhd : SESION 8 (audio) en la AMIBA 7. Tono senoidal por el DAC SPI (P4, pin 24).
--   SW[1:0] nota: 00 = 262 Hz (do), 01 = 330 Hz (mi), 10 = 392 Hz (sol), 11 = 440 Hz (la)
--   SW[2]   sube una octava     SW[3] silencio
--   SW[7]   = 1 : modo CC (diagnostico con multimetro): salida 0x00 si SW[6]=0, 0xFF si SW[6]=1
--   PB1     reset               LED[7:0] = SW (LED[7] y LED[6] reflejan el modo CC)
-- Frecuencia de muestreo fs = 50 MHz / 1024 = 48828.125 Hz (igual que la sesion 8 de la Cyclone V).
-- f_salida = paso * fs / 65536 = paso * 0.745058 Hz  (la tabla de pasos es la misma de la Cyclone V).
-- Muestra = 8 bits: parte alta de la senoidal con signo (x2) + 128 (binario con desplazamiento).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity amiba7_s08_top is
  port (
    CLK50    : in  std_logic;
    PB       : in  std_logic_vector(4 downto 0);
    SW       : in  std_logic_vector(7 downto 0);
    LED      : out std_logic_vector(7 downto 0);
    DAC_SCLK : out std_logic;
    DAC_CS_N : out std_logic;
    DAC_SDI  : out std_logic
  );
end entity;

architecture rtl of amiba7_s08_top is
  signal rst_n  : std_logic;
  signal tcnt   : unsigned(9 downto 0) := (others => '0');
  signal tick   : std_logic := '0';
  signal phase  : unsigned(15 downto 0) := (others => '0');
  signal step   : unsigned(15 downto 0);
  signal rom_q  : signed(15 downto 0);
  signal sm8    : signed(7 downto 0);
  signal value  : std_logic_vector(7 downto 0);
  signal dbusy  : std_logic;
begin
  rst_n <= not PB(0);

  -- tic de muestreo cada 1024 ciclos
  process (CLK50)
  begin
    if rising_edge(CLK50) then
      tcnt <= tcnt + 1;
      if tcnt = 1023 then tick <= '1'; else tick <= '0'; end if;
    end if;
  end process;

  process (SW)
    variable s : unsigned(15 downto 0);
  begin
    case SW(1 downto 0) is
      when "00"   => s := to_unsigned(352, 16);   -- 262.3 Hz
      when "01"   => s := to_unsigned(443, 16);   -- 330.1 Hz
      when "10"   => s := to_unsigned(526, 16);   -- 391.9 Hz
      when others => s := to_unsigned(591, 16);   -- 440.3 Hz
    end case;
    if SW(2) = '1' then s := shift_left(s, 1); end if;
    step <= s;
  end process;

  process (CLK50)
  begin
    if rising_edge(CLK50) then
      if rst_n = '0' then
        phase <= (others => '0');
      elsif tick = '1' then
        phase <= phase + step;
      end if;
    end if;
  end process;

  u_rom : entity work.sine_rom port map (addr => phase(15 downto 10), q => rom_q);

  sm8   <= rom_q(14 downto 7);                              -- +-12000/128 = +-93
  value <= x"00" when (SW(7) = '1' and SW(6) = '0') else
           x"FF" when (SW(7) = '1' and SW(6) = '1') else
           x"80" when SW(3) = '1' else
           std_logic_vector(sm8 xor "10000000");            -- con signo -> con desplazamiento (+128)

  u_dac : entity work.dac_spi
    port map (clk => CLK50, rst_n => rst_n, start => tick, value => value,
              sck => DAC_SCLK, cs_n => DAC_CS_N, sdi => DAC_SDI, busy => dbusy);

  LED <= SW;
end architecture;
