-- ============================================================================
-- Controlador de LCD 16x2 (HD44780 o compatible), bus de 8 bits, solo escritura
--   Puerto P5 de la Amiba7. RW se mantiene en '0' (escritura) para que la LCD
--   nunca maneje el bus hacia el FPGA.
--   Refresca continuamente las dos lineas (~ cada 4 ms) y repite la
--   configuracion en cada refresco para recuperarse sola.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.sap1_util_pkg.all;

entity lcd_hd44780 is
    generic (CLK_HZ : natural := 50_000_000);
    port (
        clk    : in  std_logic;
        rst    : in  std_logic;
        line1  : in  std_logic_vector(127 downto 0);   -- caracter 0 en 127..120
        line2  : in  std_logic_vector(127 downto 0);
        lcd_rs : out std_logic;
        lcd_rw : out std_logic;
        lcd_e  : out std_logic;
        lcd_d  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of lcd_hd44780 is
    constant US : natural := CLK_HZ / 1_000_000;          -- ciclos por microsegundo

    constant T_POWER : natural := 50_000 * US;   -- 50 ms tras encender
    constant T_INIT  : natural := 5_000 * US;    -- 5 ms entre comandos de inicio
    constant T_CHAR  : natural := 100 * US;      -- 100 us por caracter
    constant T_SETUP : natural := 1 * US;        -- datos estables antes de E
    constant T_PULSE : natural := 1 * US;        -- ancho de E

    type init_t is array (0 to 5) of byte_t;
    constant INIT_SEQ : init_t := (x"38", x"38", x"38", x"0C", x"01", x"06");
    --  38: 8 bits, 2 lineas, 5x8   0C: display on, sin cursor
    --  01: borrar                  06: incremento automatico

    type st_t is (POWER, LOAD, SETUP, PULSE, HOLD);
    signal st     : st_t := POWER;
    signal cnt    : natural range 0 to T_POWER := 0;
    signal init_i : natural range 0 to 6 := 0;     -- 6 = inicializacion terminada
    signal pos    : natural range 0 to 36 := 0;    -- 0-2: re-inicio (38h,0Ch,06h), 3: 80h, 4-19 linea 1, 20: C0h, 21-36 linea 2
    signal wait_t : natural range 0 to T_POWER := 0;
    -- re-inicializacion periodica (sin borrar) por si la LCD pierde la alimentacion
    signal warm   : std_logic := '0';
    signal nref   : natural range 0 to 255 := 0;
    signal rs, e  : std_logic := '0';
    signal d      : byte_t := (others => '0');
    signal t1, t2 : lcd_line_t;
begin
    g_unpack : for i in 0 to 15 generate
        t1(i) <= line1(127 - 8 * i downto 120 - 8 * i);
        t2(i) <= line2(127 - 8 * i downto 120 - 8 * i);
    end generate;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                st     <= POWER;
                cnt    <= 0;
                init_i <= 0;
                pos    <= 0;
                e      <= '0';
            else
                case st is
                    when POWER =>
                        e <= '0';
                        if cnt = T_POWER then
                            cnt <= 0;
                            st  <= LOAD;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when LOAD =>                       -- elige el siguiente byte
                        if init_i < 6 then
                            rs     <= '0';
                            d      <= INIT_SEQ(init_i);
                            wait_t <= T_INIT;
                        else
                            wait_t <= T_CHAR;
                            -- en cada refresco se repite la configuracion (sin borrar):
                            -- si la LCD se perdio al programar el FPGA, se recupera sola
                            if pos = 0 then
                                rs <= '0'; d <= x"38";
                            elsif pos = 1 then
                                rs <= '0'; d <= x"0C";
                            elsif pos = 2 then
                                rs <= '0'; d <= x"06";
                            elsif pos = 3 then
                                rs <= '0'; d <= x"80";
                            elsif pos = 20 then
                                rs <= '0'; d <= x"C0";
                            elsif pos <= 19 then
                                rs <= '1'; d <= t1(pos - 4);
                            else
                                rs <= '1'; d <= t2(pos - 21);
                            end if;
                        end if;
                        cnt <= 0;
                        st  <= SETUP;

                    when SETUP =>
                        if cnt = T_SETUP then
                            cnt <= 0;
                            e   <= '1';
                            st  <= PULSE;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when PULSE =>
                        if cnt = T_PULSE then
                            cnt <= 0;
                            e   <= '0';
                            st  <= HOLD;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when HOLD =>
                        if cnt = wait_t then
                            cnt <= 0;
                            st  <= LOAD;
                            if init_i < 6 then
                                -- en la re-inicializacion se salta el comando de borrar (01h)
                                if warm = '1' and init_i = 3 then
                                    init_i <= init_i + 2;
                                else
                                    init_i <= init_i + 1;
                                end if;
                            elsif pos = 36 then
                                pos <= 0;
                                if nref = 250 then          -- ~1 s
                                    nref   <= 0;
                                    warm   <= '1';
                                    init_i <= 0;
                                else
                                    nref <= nref + 1;
                                end if;
                            else
                                pos <= pos + 1;
                            end if;
                        else
                            cnt <= cnt + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    lcd_rs <= rs;
    lcd_rw <= '0';
    lcd_e  <= e;
    lcd_d  <= d;
end architecture;
