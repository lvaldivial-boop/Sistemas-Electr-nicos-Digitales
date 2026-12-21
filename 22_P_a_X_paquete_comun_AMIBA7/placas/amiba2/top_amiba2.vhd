-- top_amiba2.vhd : envoltura de la AMIBA 2 (Spartan-6 XC6SLX9, ISE 14.7) para
-- las practicas P a W.
-- La AMIBA 2 no tiene display de 7 segmentos con pines comprobados en este
-- manual y solo PB1 esta comprobado, asi que:
--   * el LCD 16x2 del puerto P3 (el mismo del apendice A, comprobado en
--     hardware) muestra el texto que arma cada practica (lcd1, lcd2);
--     hex no se usa en esta tarjeta;
--   * PB1 hace tres funciones segun cuanto se mantenga presionado:
--       menos de 1 s       -> paso
--       entre 1 s y 3 s    -> aux (al soltarlo)
--       3 s o mas          -> reset (mientras siga presionado)
--   * LED verdes D1..D8 <- led(0..7); LED rojo D1 <- alarma.
--   * UART del FT2232H: TX en K1, RX en K3 (sin comprobar en hardware).
-- Si conoces los pines de PB2 y PB3 (manual AMIBA 2 Rev C), puedes conectar
-- paso y aux a ellos directamente con dos antirrebotes, como en top_amiba7.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_amiba2 is
  port (clk     : in  std_logic;                     -- 50 MHz (E7)
        pb1     : in  std_logic;
        sw      : in  std_logic_vector(7 downto 0);
        led_g   : out std_logic_vector(7 downto 0);
        led_r   : out std_logic;
        uart_rx : in  std_logic;
        uart_tx : out std_logic;
        lcd_rs  : out std_logic;
        lcd_rw  : out std_logic;
        lcd_e   : out std_logic;
        lcd_d   : out std_logic_vector(7 downto 0));
end entity;

architecture rtl of top_amiba2 is
  constant T1S : natural := 50_000_000;
  constant TP  : natural := 2_500_000;                -- duracion de paso/aux: 50 ms
  signal pb      : std_logic;
  signal t_pres  : natural range 0 to 3 * T1S := 0;
  signal t_pulso : natural range 0 to TP := 0;
  signal paso, aux, rst_pb, rst : std_logic := '0';
  signal es_aux  : std_logic := '0';
  signal por     : natural range 0 to 65535 := 0;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal hex     : std_logic_vector(15 downto 0);
  signal led     : std_logic_vector(7 downto 0);
  signal alarma  : std_logic;
  signal l1, l2  : std_logic_vector(127 downto 0);
  signal d4      : std_logic_vector(3 downto 0);

begin
  u_pb : entity work.antirrebote port map (clk => clk, x => pb1, y => pb);

  -- PB1 de tres funciones
  process(clk)
  begin
    if rising_edge(clk) then
      if por /= 65535 then por <= por + 1; end if;
      sw_s1 <= sw; sw_s2 <= sw_s1;
      if pb = '1' then
        if t_pres /= 3 * T1S then t_pres <= t_pres + 1; end if;
      else
        if t_pres /= 0 and t_pres < 3 * T1S then      -- se acaba de soltar
          t_pulso <= TP;
          if t_pres < T1S then es_aux <= '0'; else es_aux <= '1'; end if;
        end if;
        t_pres <= 0;
      end if;
      if t_pulso /= 0 then t_pulso <= t_pulso - 1; end if;
    end if;
  end process;
  paso   <= '1' when t_pulso /= 0 and es_aux = '0' else '0';
  aux    <= '1' when t_pulso /= 0 and es_aux = '1' else '0';
  rst_pb <= '1' when t_pres = 3 * T1S else '0';
  rst    <= '1' when rst_pb = '1' or por /= 65535 else '0';

  u_n : entity work.nucleo
    port map (clk => clk, rst => rst, sw => sw_s2, paso => paso, aux => aux,
              uart_rx => uart_rx, uart_tx => uart_tx,
              led => led, hex => hex, alarma => alarma, lcd1 => l1, lcd2 => l2);

  led_g <= led;
  led_r <= alarma;

  -- LCD: el texto que arma cada practica (lcd1, lcd2)
  u_lcd : entity work.lcd_ctrl
    port map (clk => clk, rst_n => '1', linea1 => l1, linea2 => l2,
              lcd_rs => lcd_rs, lcd_e => lcd_e, lcd_d => d4);
  lcd_rw <= '0';
  lcd_d  <= d4 & "0000";
end architecture;
