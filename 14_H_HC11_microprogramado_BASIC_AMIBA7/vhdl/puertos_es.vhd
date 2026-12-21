-- ==========================================================================
--  puertos_es.vhd
--  Puertos de entrada/salida mapeados en memoria (direcciones del 68HC11):
--     $1000  PORTA  salida  -> LEDs
--     $1003  PORTC  entrada <- switches
--     $1004  DISPB  salida  -> display (byte bajo)
--     $1005  DISPH  salida  -> display (byte alto)
--     $100E  TCNTH  entrada <- contador libre de 16 bits (parte alta)
--     $100F  TCNTL  entrada <- contador libre (parte baja), avanza cada ciclo
--     $1010  LCDC   salida  -> comando para el LCD     entrada <- estado (bit 7 = ocupado)
--     $1011  LCDD   salida  -> dato (carácter) para el LCD
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity puertos_es is
  port (
    clk    : in  std_logic;
    ce     : in  std_logic;
    rst    : in  std_logic;
    sel    : in  std_logic;                      -- dirección en $10xx
    as_i   : in  std_logic;
    esc    : in  std_logic;
    dir    : in  std_logic_vector(7 downto 0);
    din    : in  std_logic_vector(7 downto 0);   -- del CPU
    dout   : out std_logic_vector(7 downto 0);   -- hacia el CPU
    porta  : out std_logic_vector(7 downto 0);
    portc  : in  std_logic_vector(7 downto 0);
    dispb  : out std_logic_vector(7 downto 0);
    disph  : out std_logic_vector(7 downto 0);
    -- módulo LCD externo
    lcd_wr_cmd  : out std_logic;                 -- pulso de un ciclo
    lcd_wr_dat  : out std_logic;
    lcd_ocupado : in  std_logic
  );
end entity;

architecture rtl of puertos_es is
  signal pa, db, dh : std_logic_vector(7 downto 0) := (others => '0');
  signal tcnt       : unsigned(15 downto 0) := (others => '0');
  signal escribe    : std_logic;
begin
  escribe    <= ce and sel and as_i and esc;
  lcd_wr_cmd <= escribe when dir = x"10" else '0';
  lcd_wr_dat <= escribe when dir = x"11" else '0';

  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        pa <= (others => '0');
        db <= (others => '0');
        dh <= (others => '0');
      elsif ce = '1' then
        tcnt <= tcnt + 1;
        if sel = '1' and as_i = '1' and esc = '1' then
          case dir is
            when x"00"  => pa <= din;
            when x"04"  => db <= din;
            when x"05"  => dh <= din;
            when others => null;
          end case;
        end if;
      end if;
    end if;
  end process;

  process (dir, pa, portc, db, dh, tcnt, lcd_ocupado)
  begin
    case dir is
      when x"00"  => dout <= pa;
      when x"03"  => dout <= portc;
      when x"04"  => dout <= db;
      when x"05"  => dout <= dh;
      when x"0E"  => dout <= std_logic_vector(tcnt(15 downto 8));
      when x"0F"  => dout <= std_logic_vector(tcnt(7 downto 0));
      when x"10"  => dout <= lcd_ocupado & "0000000";
      when others => dout <= x"00";
    end case;
  end process;

  porta <= pa;
  dispb <= db;
  disph <= dh;
end architecture;
