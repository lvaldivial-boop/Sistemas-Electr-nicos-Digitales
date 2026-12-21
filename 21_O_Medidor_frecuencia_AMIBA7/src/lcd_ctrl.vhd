-- lcd_ctrl.vhd : controlador LCD 16x2 (HD44780) en modo de 4 bits, solo escritura (R/W a GND)
-- Reloj de 50 MHz. Inicializa el LCD y refresca continuamente las dos lineas.
-- Cada pasada usa una copia de las lineas tomada al empezarla.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_ctrl is
  port (
    clk    : in  std_logic;                       -- 50 MHz
    rst_n  : in  std_logic;                       -- reset activo en bajo
    linea1 : in  std_logic_vector(127 downto 0);  -- 16 caracteres ASCII, el primero en los bits 127..120
    linea2 : in  std_logic_vector(127 downto 0);
    lcd_rs : out std_logic;
    lcd_e  : out std_logic;
    lcd_d  : out std_logic_vector(3 downto 0)     -- D7..D4 del LCD
  );
end entity;

architecture rtl of lcd_ctrl is
  type estado_t is (S_POWER, S_LOAD, S_SETUP, S_E1, S_E0, S_NEXT);
  signal st      : estado_t := S_POWER;
  signal cnt     : integer range 0 to 4_000_000 := 2_500_000;  -- 50 ms
  signal idx     : integer range 0 to 33 := 0;
  signal en_init : boolean := true;
  signal mitad   : std_logic := '0';

  -- elemento actual (calculado de idx)
  signal cur_rs    : std_logic;
  signal cur_val   : std_logic_vector(7 downto 0);
  signal cur_solo  : boolean;                -- true: solo se envia el nibble alto
  signal cur_delay : integer range 0 to 300_000;

  type char_arr_t is array (0 to 15) of std_logic_vector(7 downto 0);
  signal ch1, ch2 : char_arr_t;
  -- copia de las lineas tomada al inicio de cada refresco: el texto de una pasada no cambia
  -- a la mitad aunque la entrada cambie (evita mostrar un decimal viejo con un binario nuevo)
  signal lat1, lat2 : std_logic_vector(127 downto 0) := (others => '0');

  signal rs_r : std_logic := '0';
  signal e_r  : std_logic := '0';
  signal d_r  : std_logic_vector(3 downto 0) := "0000";
begin
  lcd_rs <= rs_r;
  lcd_e  <= e_r;
  lcd_d  <= d_r;

  g_chars : for k in 0 to 15 generate
    ch1(k) <= lat1(127 - 8*k downto 120 - 8*k);
    ch2(k) <= lat2(127 - 8*k downto 120 - 8*k);
  end generate;

  -- tabla de elementos: inicializacion (idx 0..7) y ciclo de refresco (idx 0..33)
  process(en_init, idx, ch1, ch2)
    variable i : integer;
  begin
    cur_rs    <= '0';
    cur_val   <= x"00";
    cur_solo  <= false;
    cur_delay <= 2_500;                       -- 50 us
    if en_init then
      case idx is
        when 0 => cur_val <= x"30"; cur_solo <= true; cur_delay <= 250_000;  -- 5 ms
        when 1 => cur_val <= x"30"; cur_solo <= true; cur_delay <= 10_000;   -- 200 us
        when 2 => cur_val <= x"30"; cur_solo <= true; cur_delay <= 10_000;
        when 3 => cur_val <= x"20"; cur_solo <= true; cur_delay <= 10_000;   -- pasa a 4 bits
        when 4 => cur_val <= x"28";                                          -- 4 bits, 2 lineas, 5x8
        when 5 => cur_val <= x"0C";                                          -- display ON, cursor OFF
        when 6 => cur_val <= x"01"; cur_delay <= 100_000;                    -- limpiar (2 ms)
        when others => cur_val <= x"06";                                     -- incremento, sin desplazar
      end case;
    else
      if idx = 0 then
        cur_val <= x"80";                                                    -- DDRAM 0x00 (linea 1)
      elsif idx <= 16 then
        i := idx - 1;
        cur_rs  <= '1';
        cur_val <= ch1(i);
      elsif idx = 17 then
        cur_val <= x"C0";                                                    -- DDRAM 0x40 (linea 2)
      else
        i := idx - 18;
        cur_rs  <= '1';
        cur_val <= ch2(i);
      end if;
    end if;
  end process;

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        st      <= S_POWER;
        cnt     <= 2_500_000;
        idx     <= 0;
        en_init <= true;
        mitad   <= '0';
        e_r     <= '0';
        rs_r    <= '0';
        d_r     <= "0000";
      elsif cnt > 0 then
        cnt <= cnt - 1;
      else
        case st is
          when S_POWER =>
            st <= S_LOAD;

          when S_LOAD =>
            mitad <= '0';
            st    <= S_SETUP;

          when S_SETUP =>                      -- RS y datos estables antes de E
            rs_r <= cur_rs;
            if mitad = '0' then d_r <= cur_val(7 downto 4);
            else                d_r <= cur_val(3 downto 0);
            end if;
            e_r <= '0';
            cnt <= 50;                          -- 1 us
            st  <= S_E1;

          when S_E1 =>                          -- E en alto (>= 450 ns)
            e_r <= '1';
            cnt <= 50;
            st  <= S_E0;

          when S_E0 =>                          -- E en bajo: el LCD captura
            e_r <= '0';
            if mitad = '0' and not cur_solo then
              mitad <= '1';
              cnt   <= 50;
              st    <= S_SETUP;
            else
              cnt <= cur_delay;                 -- tiempo de ejecucion
              st  <= S_NEXT;
            end if;

          when S_NEXT =>
            if en_init then
              if idx = 7 then
                en_init <= false;
                idx     <= 0;
                lat1    <= linea1;            -- primera copia del texto
                lat2    <= linea2;
              else
                idx <= idx + 1;
              end if;
            else
              if idx = 33 then
                idx  <= 0;
                lat1 <= linea1;               -- nueva copia para la siguiente pasada
                lat2 <= linea2;
              else
                idx <= idx + 1;
              end if;
            end if;
            st <= S_LOAD;
        end case;
      end if;
    end if;
  end process;
end architecture;
