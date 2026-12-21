-- ============================================================================
-- Controlador de LCD 16x2 HD44780 en modo de 4 BITS (solo escritura)
--   Para el "LCD Keypad Shield" de Arduino montado en la Cyclone V GX Starter Kit.
--   El shield trae RW soldado a GND y solo conecta D4..D7.
--   lcd_d(3..0) = D7..D4 de la LCD.
--   Cada byte se envia en dos mitades: primero el nibble alto, luego el bajo.
--
--   Inicializacion (hoja de datos HD44780, "initializing by instruction"):
--     espera 50 ms -> 3h, 3h, 3h, 2h (nibbles sueltos) -> 28h, 0Ch, 01h, 06h
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use work.sap1_util_pkg.all;

entity lcd_hd44780_4bit is
    generic (CLK_HZ : natural := 50_000_000);
    port (
        clk    : in  std_logic;
        rst    : in  std_logic;
        line1  : in  std_logic_vector(127 downto 0);   -- caracter 0 en 127..120
        line2  : in  std_logic_vector(127 downto 0);
        lcd_rs : out std_logic;
        lcd_e  : out std_logic;
        lcd_d  : out std_logic_vector(3 downto 0)      -- D7..D4
    );
end entity;

architecture rtl of lcd_hd44780_4bit is
    constant US : natural := CLK_HZ / 1_000_000;

    constant T_POWER : natural := 50_000 * US;   -- 50 ms tras encender
    constant T_INIT  : natural := 5_000 * US;    -- 5 ms en la inicializacion
    constant T_CHAR  : natural := 100 * US;      -- 100 us por caracter
    constant T_SETUP : natural := 1 * US;
    constant T_PULSE : natural := 1 * US;
    constant T_GAP   : natural := 2 * US;        -- entre nibble alto y bajo

    -- 4 nibbles sueltos + 4 comandos completos
    constant N_INIT : natural := 8;
    type init_t is array (0 to N_INIT - 1) of byte_t;
    constant INIT_SEQ : init_t := (x"30", x"30", x"30", x"20",   -- nibbles (solo bits 7..4)
                                   x"28", x"0C", x"01", x"06");
    --  28: 4 bits, 2 lineas, 5x8   0C: display on   01: borrar   06: incremento

    type st_t is (POWER, LOAD, SETUP_H, PULSE_H, GAP, SETUP_L, PULSE_L, HOLD);
    signal st      : st_t := POWER;
    signal cnt     : natural range 0 to T_POWER := 0;
    signal init_i  : natural range 0 to N_INIT := 0;   -- N_INIT = inicializacion terminada
    signal pos     : natural range 0 to 33 := 0;
    signal wait_t  : natural range 0 to T_POWER := 0;
    signal one_nib : std_logic := '0';                 -- '1' = enviar solo el nibble alto
    -- re-inicializacion periodica (sin borrar) por si la LCD pierde la alimentacion
    signal warm   : std_logic := '0';
    signal nref   : natural range 0 to 255 := 0;
    signal rs, e   : std_logic := '0';
    signal byte    : byte_t := (others => '0');
    signal nib     : std_logic_vector(3 downto 0) := (others => '0');
    signal t1, t2  : lcd_line_t;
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

                    when LOAD =>
                        if init_i < N_INIT then
                            rs     <= '0';
                            byte   <= INIT_SEQ(init_i);
                            wait_t <= T_INIT;
                            if init_i < 4 then one_nib <= '1'; else one_nib <= '0'; end if;
                        else
                            wait_t  <= T_CHAR;
                            one_nib <= '0';
                            if pos = 0 then
                                rs <= '0'; byte <= x"80";
                            elsif pos = 17 then
                                rs <= '0'; byte <= x"C0";
                            elsif pos <= 16 then
                                rs <= '1'; byte <= t1(pos - 1);
                            else
                                rs <= '1'; byte <= t2(pos - 18);
                            end if;
                        end if;
                        cnt <= 0;
                        st  <= SETUP_H;

                    when SETUP_H =>                       -- nibble alto
                        nib <= byte(7 downto 4);
                        if cnt = T_SETUP then
                            cnt <= 0; e <= '1'; st <= PULSE_H;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when PULSE_H =>
                        if cnt = T_PULSE then
                            cnt <= 0; e <= '0';
                            if one_nib = '1' then st <= HOLD; else st <= GAP; end if;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when GAP =>
                        if cnt = T_GAP then
                            cnt <= 0; st <= SETUP_L;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when SETUP_L =>                       -- nibble bajo
                        nib <= byte(3 downto 0);
                        if cnt = T_SETUP then
                            cnt <= 0; e <= '1'; st <= PULSE_L;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when PULSE_L =>
                        if cnt = T_PULSE then
                            cnt <= 0; e <= '0'; st <= HOLD;
                        else
                            cnt <= cnt + 1;
                        end if;

                    when HOLD =>
                        if cnt = wait_t then
                            cnt <= 0;
                            st  <= LOAD;
                            if init_i < N_INIT then
                                -- en la re-inicializacion se salta el comando de borrar (01h)
                                if warm = '1' and init_i = 5 then
                                    init_i <= init_i + 2;
                                else
                                    init_i <= init_i + 1;
                                end if;
                            elsif pos = 33 then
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
    lcd_e  <= e;
    lcd_d  <= nib;
end architecture;
