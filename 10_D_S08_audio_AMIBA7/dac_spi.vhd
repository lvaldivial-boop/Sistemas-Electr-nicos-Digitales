-- dac_spi.vhd : escritura del DAC MCP48FVB01 (8 bits, SPI) de la AMIBA 7.
-- Trama de 24 bits, MSB primero, SPI modo 0 (SCK en reposo = '0'):
--   byte 1 = comando : direccion 00000 (DAC0), comando 00 (escritura), 0   -> x"00"
--   byte 2..3 = dato de 16 bits, justificado a la derecha (8 bits en D7..D0) -> x"00" & valor
-- Segun la hoja de datos del MCP48FVBXX: DAC0 esta en la direccion 00h, el comando 00 es
-- escritura, y el dato de 8 bits va justificado a la derecha. La salida cambia con LAT en bajo.
-- SCK = 50 MHz / 8 = 6.25 MHz (el DAC admite hasta 20 MHz).
-- Tiempos: CS->primer SCK = 80 ns (>= 60 ns); ultimo SCK->CS = 140 ns (>= 100 ns);
--          CS en alto = 80 ns (>= 50 ns).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity dac_spi is
  generic (CMD_BYTE : std_logic_vector(7 downto 0) := x"00");
  port (
    clk   : in  std_logic;
    rst_n : in  std_logic;
    start : in  std_logic;                       -- pulso de 1 ciclo
    value : in  std_logic_vector(7 downto 0);
    sck   : out std_logic;
    cs_n  : out std_logic;
    sdi   : out std_logic;
    busy  : out std_logic
  );
end entity;

architecture rtl of dac_spi is
  type state_t is (IDLE, SETUP, BITS, HOLD, GAP);
  signal state : state_t := IDLE;
  signal sh    : std_logic_vector(23 downto 0) := (others => '0');
  signal p     : integer range 0 to 7  := 0;     -- fase dentro del bit
  signal bitn  : integer range 0 to 23 := 0;
  signal cnt   : integer range 0 to 7  := 0;
  signal sck_r : std_logic := '0';
  signal cs_r  : std_logic := '1';
  signal sdi_r : std_logic := '0';
  signal busy_r: std_logic := '0';
begin
  sck <= sck_r; cs_n <= cs_r; sdi <= sdi_r; busy <= busy_r;

  process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= IDLE; sck_r <= '0'; cs_r <= '1'; sdi_r <= '0'; busy_r <= '0';
      else
        case state is
          when IDLE =>
            sck_r <= '0'; cs_r <= '1';
            if start = '1' then
              sh     <= CMD_BYTE & x"00" & value;
              cs_r   <= '0';
              sdi_r  <= CMD_BYTE(7);
              busy_r <= '1';
              cnt    <= 0;
              state  <= SETUP;
            end if;
          when SETUP =>
            if cnt = 3 then
              cnt <= 0; p <= 0; bitn <= 0; state <= BITS;
            else
              cnt <= cnt + 1;
            end if;
          when BITS =>
            if p = 3 then
              sck_r <= '1';                      -- flanco de subida: el DAC lee SDI
            end if;
            if p = 7 then
              sck_r <= '0';
              if bitn = 23 then
                cnt <= 0; state <= HOLD;
              else
                sdi_r <= sh(22 - bitn);          -- siguiente bit (MSB primero)
                bitn  <= bitn + 1;
              end if;
              p <= 0;
            else
              p <= p + 1;
            end if;
          when HOLD =>
            if cnt = 6 then
              cs_r <= '1'; cnt <= 0; state <= GAP;
            else
              cnt <= cnt + 1;
            end if;
          when GAP =>
            if cnt = 3 then
              busy_r <= '0'; state <= IDLE;
            else
              cnt <= cnt + 1;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
