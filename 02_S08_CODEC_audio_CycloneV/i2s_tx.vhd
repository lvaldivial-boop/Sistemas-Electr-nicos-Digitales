-- i2s_tx.vhd : transmisor I2S esclavo de 16 bits (el CODEC es maestro y
-- genera BCLK y DACLRCK). Se trabaja en el dominio del reloj de 50 MHz:
-- BCLK y LRCK se sincronizan y se detectan sus flancos.
-- Formato I2S: el MSB sale un BCLK despues del cambio de LRCK.
-- frame_tick: pulso al comienzo de cada trama izquierda (LRCK pasa a '0').
-- LRCK se retrasa un ciclo extra para que su cambio se detecte siempre
-- despues del flanco de BCLK con el que cambia.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity i2s_tx is
  port (
    clk        : in  std_logic;
    rst_n      : in  std_logic;
    bclk       : in  std_logic;
    lrck       : in  std_logic;
    sample     : in  signed(15 downto 0);   -- mismo dato para izquierdo y derecho
    frame_tick : out std_logic;
    dacdat     : out std_logic
  );
end entity;

architecture rtl of i2s_tx is
  signal bclk_m, bclk_s, bclk_p : std_logic := '0';
  signal lrck_m, lrck_s, lrck_d, lrck_p : std_logic := '0';
  signal new_frame : std_logic := '0';
  signal sh        : std_logic_vector(15 downto 0) := (others => '0');
  signal nb        : integer range 0 to 16 := 16;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      bclk_m <= bclk;  bclk_s <= bclk_m;  bclk_p <= bclk_s;
      lrck_m <= lrck;  lrck_s <= lrck_m;  lrck_d <= lrck_s;  lrck_p <= lrck_d;
      frame_tick <= '0';

      if rst_n = '0' then
        new_frame <= '0'; nb <= 16; dacdat <= '0';
      else
        -- flanco de bajada de BCLK: actualizar la salida
        if bclk_p = '1' and bclk_s = '0' then
          if new_frame = '1' then
            dacdat    <= sample(15);
            sh        <= std_logic_vector(sample(14 downto 0)) & '0';
            nb        <= 1;
            new_frame <= '0';
          elsif nb < 16 then
            dacdat <= sh(15);
            sh     <= sh(14 downto 0) & '0';
            nb     <= nb + 1;
          else
            dacdat <= '0';
          end if;
        end if;

        -- cambio de LRCK: nueva trama (izquierda si pasa a '0')
        if lrck_d /= lrck_p then
          new_frame <= '1';
          if lrck_d = '0' then
            frame_tick <= '1';
          end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
