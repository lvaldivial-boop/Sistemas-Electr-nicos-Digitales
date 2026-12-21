-- top_amiba7.vhd : envoltura de la AMIBA 7 (Spartan-7 XC7S25, Vivado) para
-- las practicas P a W. Instancia la entidad 'nucleo' de la practica que se
-- agregue al proyecto y conecta sus senales a la tarjeta:
--   PB1 = reset, PB2 = paso, PB3 = aux (activos en alto, con antirrebote)
--   SW1..SW8 -> sw(0..7)       LED1..LED8 <- led(0..7)
--   display de 4 digitos <- hex(15..0); el punto decimal enciende con 'alarma'
--   UART del FTDI: UART_RXD (R11), UART_TXD (N11), 115200 8N1
--   LCD 16x2 en el puerto P5 <- lcd1 y lcd2 (el texto de cada practica);
--   modo de 4 bits como en el apendice D: RW = 0, D0..D3 = 0. PB1 (reset)
--   repite la inicializacion del LCD.
library ieee;
use ieee.std_logic_1164.all;

entity top_amiba7 is
  port (CLK50    : in  std_logic;
        PB       : in  std_logic_vector(4 downto 0);
        SW       : in  std_logic_vector(7 downto 0);
        LED      : out std_logic_vector(7 downto 0);
        SEG      : out std_logic_vector(7 downto 0);
        AN       : out std_logic_vector(3 downto 0);
        UART_RXD : in  std_logic;
        UART_TXD : out std_logic;
        LCD_RS   : out std_logic;
        LCD_RW   : out std_logic;
        LCD_E    : out std_logic;
        LCD_D    : out std_logic_vector(7 downto 0));
end entity;

architecture rtl of top_amiba7 is
  signal rst_b, paso, aux, rst : std_logic;
  signal sw_s1, sw_s2 : std_logic_vector(7 downto 0) := (others => '0');
  signal hex    : std_logic_vector(15 downto 0);
  signal alarma : std_logic;
  signal seg_i  : std_logic_vector(7 downto 0);
  signal por    : natural range 0 to 65535 := 0;     -- reset de encendido (1.3 ms)
  signal l1, l2 : std_logic_vector(127 downto 0);
  signal d4     : std_logic_vector(3 downto 0);
  signal rst_n  : std_logic;
begin
  u_r : entity work.antirrebote port map (clk => CLK50, x => PB(0), y => rst_b);
  u_p : entity work.antirrebote port map (clk => CLK50, x => PB(1), y => paso);
  u_a : entity work.antirrebote port map (clk => CLK50, x => PB(2), y => aux);

  process(CLK50)
  begin
    if rising_edge(CLK50) then
      sw_s1 <= SW; sw_s2 <= sw_s1;
      if por /= 65535 then por <= por + 1; end if;
    end if;
  end process;
  rst <= '1' when rst_b = '1' or por /= 65535 else '0';

  u_n : entity work.nucleo
    port map (clk => CLK50, rst => rst, sw => sw_s2, paso => paso, aux => aux,
              uart_rx => UART_RXD, uart_tx => UART_TXD,
              led => LED, hex => hex, alarma => alarma, lcd1 => l1, lcd2 => l2);

  u_d : entity work.display_hex4
    port map (clk => CLK50, valor => hex, seg => seg_i, an => AN);
  SEG <= (not alarma) & seg_i(6 downto 0);          -- punto activo en bajo

  -- LCD 16x2 (lcd_ctrl de la sesion 11)
  rst_n <= not rst;
  u_lcd : entity work.lcd_ctrl
    port map (clk => CLK50, rst_n => rst_n, linea1 => l1, linea2 => l2,
              lcd_rs => LCD_RS, lcd_e => LCD_E, lcd_d => d4);
  LCD_RW <= '0';
  LCD_D  <= d4 & "0000";
end architecture;
