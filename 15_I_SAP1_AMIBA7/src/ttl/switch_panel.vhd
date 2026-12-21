-- ============================================================================
-- Interruptores S1-S4 del SAP-1 (Fig. 10-12), manejados por el FPGA
--   S1 (s1_a)    : direccion para programar
--   S2 (s2_run)  : '1' = RUN, '0' = PROG
--   S3 (s3_d)    : dato. El 74189 entrega el COMPLEMENTO de lo que guarda,
--                  asi que aqui se escribe el dato complementado para que en
--                  el bus W aparezca el valor correcto.
--   S4 (s4_we_n) : boton de escritura (pulso en bajo)
--
--   Al encender, "teclea" el programa de ejemplo del capitulo 10 en la RAM,
--   igual que lo haria el operador con los interruptores.
--   Despues escribe lo que llegue por ram_we (botones o PuTTY).
--   Tambien guarda una copia de la RAM para los displays, la LCD y el
--   listado de PuTTY (los 74189 solo tienen un puerto de lectura).
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity switch_panel is
    port (
        clk       : in  std_logic;
        por       : in  std_logic;
        run       : in  std_logic;
        ram_we    : in  std_logic;
        ram_waddr : in  std_logic_vector(3 downto 0);
        ram_wdata : in  std_logic_vector(7 downto 0);
        mon_addr  : in  std_logic_vector(3 downto 0);
        ser_addr  : in  std_logic_vector(3 downto 0);
        s1_a      : out std_logic_vector(3 downto 0);
        s3_d      : out std_logic_vector(7 downto 0);
        s2_run    : out std_logic;
        s4_we_n   : out std_logic;
        mon_data  : out std_logic_vector(7 downto 0);
        ser_data  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of switch_panel is
    type mem_t is array (0 to 15) of std_logic_vector(7 downto 0);
    constant PROG : mem_t := (x"09", x"1A", x"1B", x"2C", x"E0", x"F0", x"FF", x"FF",
                              x"FF", x"10", x"14", x"18", x"04", x"FF", x"FF", x"FF");
    signal mirror : mem_t := PROG;

    type st_t is (BOOT, IDLE, SETUP, PULSE, HOLD);
    signal st      : st_t := BOOT;
    signal cnt     : natural range 0 to 15 := 0;
    signal boot_i  : natural range 0 to 16 := 0;
    signal a       : std_logic_vector(3 downto 0) := (others => '0');
    signal d       : std_logic_vector(7 downto 0) := (others => '0');
    signal we_n    : std_logic := '1';
    signal busy    : std_logic;
    signal pend    : std_logic := '0';
    signal pa      : std_logic_vector(3 downto 0) := (others => '0');
    signal pd      : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if ram_we = '1' then             -- guarda la peticion
                pend <= '1';
                pa   <= ram_waddr;
                pd   <= ram_wdata;
            end if;
            if por = '1' then
                st     <= BOOT;
                boot_i <= 0;
                we_n   <= '1';
            else
                case st is
                    when BOOT =>
                        if boot_i = 16 then
                            st <= IDLE;
                        else
                            a      <= std_logic_vector(to_unsigned(boot_i, 4));
                            d      <= PROG(boot_i);
                            boot_i <= boot_i + 1;
                            cnt    <= 0;
                            st     <= SETUP;
                        end if;
                    when IDLE =>
                        if pend = '1' and ram_we = '0' then
                            pend <= '0';
                            a    <= pa;
                            d    <= pd;
                            mirror(to_integer(unsigned(pa))) <= pd;
                            cnt  <= 0;
                            st   <= SETUP;
                        end if;
                    when SETUP =>                -- direccion y dato estables
                        if cnt = 3 then cnt <= 0; we_n <= '0'; st <= PULSE;
                        else cnt <= cnt + 1; end if;
                    when PULSE =>                -- S4 presionado
                        if cnt = 7 then cnt <= 0; we_n <= '1'; st <= HOLD;
                        else cnt <= cnt + 1; end if;
                    when HOLD =>
                        if cnt = 3 then
                            cnt <= 0;
                            if boot_i < 16 then
                                st <= BOOT;          -- sigue tecleando el programa
                            else
                                st <= IDLE;
                            end if;
                        else cnt <= cnt + 1; end if;
                end case;
            end if;
        end if;
    end process;

    busy     <= '0' when st = IDLE else '1';
    s1_a     <= a;
    s3_d     <= not d;
    s4_we_n  <= we_n;
    s2_run   <= run and not busy;
    mon_data <= mirror(to_integer(unsigned(mon_addr)));
    ser_data <= mirror(to_integer(unsigned(ser_addr)));
end architecture;
