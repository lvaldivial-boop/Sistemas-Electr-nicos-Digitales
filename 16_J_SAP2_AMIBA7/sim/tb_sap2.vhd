-- ============================================================================
-- Banco de prueba del SAP-2 completo
--   1) El programa precargado (12 x 8) debe dar OUT 3 = 60H en los LEDs.
--   2) Por el UART (como PuTTY) se ensambla la division 20 / 6 y se ejecuta
--      con G: los LEDs deben terminar en 02H (residuo) despues de 03H.
--   La consola muestra lo que la tarjeta responde ("PUTTY> ...").
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sap2 is
end entity;

architecture sim of tb_sap2 is
    constant BAUD  : natural := 115_200;
    constant BIT_T : time    := 1 sec / BAUD;

    signal clk     : std_logic := '0';
    signal rx_line : std_logic := '1';
    signal tx_line : std_logic;
    signal led     : std_logic_vector(7 downto 0);
    signal seg     : std_logic_vector(6 downto 0);
    signal an      : std_logic_vector(3 downto 0);
    signal dot, lcd_rs, lcd_rw, lcd_e : std_logic;
    signal lcd_d   : std_logic_vector(7 downto 0);
    signal done    : boolean := false;

    procedure send_char (signal l : out std_logic; c : character) is
        variable b : std_logic_vector(7 downto 0);
    begin
        b := std_logic_vector(to_unsigned(character'pos(c), 8));
        l <= '0'; wait for BIT_T;
        for i in 0 to 7 loop
            l <= b(i); wait for BIT_T;
        end loop;
        l <= '1'; wait for BIT_T;
    end procedure;

    procedure send_line (signal l : out std_logic; s : string) is
    begin
        for i in s'range loop
            send_char(l, s(i));
        end loop;
        send_char(l, CR);
        wait for 3 ms;
    end procedure;
begin
    clk <= not clk after 10 ns when not done;

    dut : entity work.sap2_amiba7_top
        generic map (CLK_HZ => 50_000_000, CPU_HZ => 100_000, FAST_HZ => 200_000, BAUD => BAUD)
        port map (clk_50 => clk, sw => x"0F", pb => "00000",
                  led => led, seg => seg, dot => dot, an => an,
                  uart_rxd => rx_line, uart_txd => tx_line,
                  lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);

    term : process
        variable b      : std_logic_vector(7 downto 0);
        variable line_s : string(1 to 80);
        variable n      : natural := 0;
    begin
        wait until falling_edge(tx_line);
        wait for BIT_T / 2;
        for i in 0 to 7 loop
            wait for BIT_T;
            b(i) := tx_line;
        end loop;
        wait for BIT_T;
        if b = x"0A" then
            report "PUTTY> " & line_s(1 to n);
            n := 0;
        elsif b /= x"0D" and n < 80 then
            n := n + 1;
            line_s(n) := character'val(to_integer(unsigned(b)));
        end if;
    end process;

    stim : process
    begin
        wait for 35 ms;                       -- ayuda + programa precargado
        assert led = x"60"
            report "ERROR: 12 x 8 dio " & integer'image(to_integer(unsigned(led))) severity error;
        send_line(rx_line, "0800 MVI A,14");
        send_line(rx_line, "MVI B,06");
        send_line(rx_line, "MVI C,00");
        send_line(rx_line, "SUB B");
        send_line(rx_line, "JM 080E");
        send_line(rx_line, "INR C");
        send_line(rx_line, "JMP 0806");
        send_line(rx_line, "ADD B");
        send_line(rx_line, "MOV B,A");
        send_line(rx_line, "MOV A,C");
        send_line(rx_line, "OUT 03");
        send_line(rx_line, "MOV A,B");
        send_line(rx_line, "OUT 03");
        send_line(rx_line, "HLT");
        send_line(rx_line, "G 0800");
        wait for 40 ms;                       -- respuestas pendientes + ejecucion
        assert led = x"02"
            report "ERROR: residuo = " & integer'image(to_integer(unsigned(led))) severity error;
        if led = x"02" then
            report "OK: 12 x 8 = 60H y 20 / 6 = 3 residuo 2" severity note;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
