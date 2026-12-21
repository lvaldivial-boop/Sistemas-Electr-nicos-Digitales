-- ============================================================================
-- Banco de prueba del sistema completo por el puerto serial
--   Carga por "PuTTY" (UART simulado) un programa nuevo:  5 + 3 + 2 - 1 = 9
--   lo ejecuta con G y verifica LEDs = 09h. Imprime en consola lo que la
--   tarjeta responde por el UART.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_top_serial is
end entity;

architecture sim of tb_top_serial is
    constant BAUD  : natural := 115_200;
    constant BIT_T : time    := 1 sec / BAUD;

    signal clk     : std_logic := '0';
    signal rx_line : std_logic := '1';    -- PC -> FPGA
    signal tx_line : std_logic;           -- FPGA -> PC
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
        wait for 2 ms;                    -- deja que responda
    end procedure;
begin
    clk <= not clk after 10 ns when not done;

    dut : entity work.sap1_amiba7_top
        generic map (CLK_HZ => 50_000_000, CPU_HZ => 2, FAST_HZ => 500_000, BAUD => BAUD)
        port map (clk_50 => clk, sw => x"00", pb => "00000",
                  led => led, seg => seg, dot => dot, an => an,
                  uart_rxd => rx_line, uart_txd => tx_line,
                  lcd_rs => lcd_rs, lcd_rw => lcd_rw, lcd_e => lcd_e, lcd_d => lcd_d);

    -- "Terminal": imprime lo que transmite la FPGA, linea por linea
    term : process
        variable b    : std_logic_vector(7 downto 0);
        variable line_s : string(1 to 80);
        variable n    : natural := 0;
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
        wait for 30 ms;                   -- deja terminar el mensaje de ayuda
        send_line(rx_line, "0 LDA 9");
        send_line(rx_line, "1 add a");
        send_line(rx_line, "2 ADD B");
        send_line(rx_line, "3 SUB C");
        send_line(rx_line, "4 OUT");
        send_line(rx_line, "5 HLT");
        send_line(rx_line, "9 05");
        send_line(rx_line, "A 3");
        send_line(rx_line, "B 02h");
        send_line(rx_line, "C 01");
        send_line(rx_line, "7 XYZ");      -- debe responder ERROR
        send_line(rx_line, "L");
        wait for 25 ms;               -- el listado tarda ~20 ms a 115200
        send_line(rx_line, "G");
        wait for 3 ms;

        assert led = x"09"
            report "ERROR: LEDs = " & integer'image(to_integer(unsigned(led))) &
                   " (se esperaba 9)" severity error;
        if led = x"09" then
            report "OK: el programa cargado por serial dio OUT = 09h" severity note;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
