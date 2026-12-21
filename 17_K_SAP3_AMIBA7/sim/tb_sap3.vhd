-- ============================================================================
-- Banco de prueba del SAP-3 completo
--   1) El programa precargado (ejemplo 12-1, 700 + 900 = 0640H) manda 06H y
--      40H al puerto 3: los LEDs deben terminar en 40H.
--   2) Por el UART (como PuTTY) se ensambla 200 x 150 con DAD y se ejecuta
--      con G: los LEDs deben terminar en 30H (7530H = 30000).
--   3) Se ensambla el programa del mensaje (apuntador HL, CALL, PUSH/POP y
--      OUT 04) y la terminal debe recibir "SAP-3 AMIBA7".
--   4) Teclas para el programa: un ciclo con IN 02 repite lo que se escribe
--      hasta Enter ("AB"); con Esc el monitor detiene el programa.
--   La consola muestra lo que la tarjeta responde ("PUTTY> ...").
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sap3 is
end entity;

architecture sim of tb_sap3 is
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
    signal got_msg : boolean := false;
    signal got_ab  : boolean := false;
    signal got_esc : boolean := false;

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
        wait for 4 ms;
    end procedure;
begin
    clk <= not clk after 10 ns when not done;

    dut : entity work.sap3_amiba7_top
        generic map (CLK_HZ => 50_000_000, CPU_HZ => 100_000, FAST_HZ => 400_000, BAUD => BAUD)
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
            if n >= 12 then
                if line_s(n - 11 to n) = "SAP-3 AMIBA7" then
                    got_msg <= true;
                end if;
            end if;
            if n >= 2 then
                if line_s(n - 1 to n) = "AB" then
                    got_ab <= true;
                end if;
            end if;
            if n >= 14 then
                if line_s(1 to 14) = "DETENIDO (Esc)" then
                    got_esc <= true;
                end if;
            end if;
            n := 0;
        elsif b /= x"0D" and n < 80 then
            n := n + 1;
            line_s(n) := character'val(to_integer(unsigned(b)));
        end if;
    end process;

    stim : process
    begin
        wait for 45 ms;                       -- ayuda + programa precargado
        assert led = x"40"
            report "ERROR: el programa precargado dio " & integer'image(to_integer(unsigned(led)))
            severity error;
        -- 200 x 150 = 30000 = 7530H
        send_line(rx_line, "0800 LXI SP,E000");
        send_line(rx_line, "LXI H,0000");
        send_line(rx_line, "LXI D,00C8");
        send_line(rx_line, "MVI B,96");
        send_line(rx_line, "DAD D");
        send_line(rx_line, "DCR B");
        send_line(rx_line, "JNZ 080B");
        send_line(rx_line, "CALL 0820");
        send_line(rx_line, "HLT");
        send_line(rx_line, "0820 MOV A,H");
        send_line(rx_line, "OUT 03");
        send_line(rx_line, "MOV A,L");
        send_line(rx_line, "OUT 03");
        send_line(rx_line, "RET");
        send_line(rx_line, "L 0800");
        wait for 50 ms;                       -- listado de 16 lineas
        send_line(rx_line, "G 0800");
        wait for 20 ms;
        assert led = x"30"
            report "ERROR: 200 x 150, byte bajo = " & integer'image(to_integer(unsigned(led)))
            severity error;
        send_line(rx_line, "V");
        -- mensaje con apuntador, subrutina y pila
        send_line(rx_line, "0800 LXI SP,E000");
        send_line(rx_line, "LXI H,0900");
        send_line(rx_line, "CALL 0820");
        send_line(rx_line, "HLT");
        send_line(rx_line, "0820 PUSH PSW");
        send_line(rx_line, "MOV A,M");
        send_line(rx_line, "ORA A");
        send_line(rx_line, "JZ 082C");
        send_line(rx_line, "OUT 04");
        send_line(rx_line, "INX H");
        send_line(rx_line, "JMP 0821");
        send_line(rx_line, "POP PSW");
        send_line(rx_line, "RET");
        send_line(rx_line, "0900 53 41 50 2D 33 20 41");
        send_line(rx_line, "4D 49 42 41 37 0D 0A");
        send_line(rx_line, "00");
        send_line(rx_line, "G");
        wait for 15 ms;
        assert got_msg report "ERROR: no llego el mensaje SAP-3 AMIBA7" severity error;
        -- teclas para el programa por IN 02
        send_line(rx_line, "0900 IN 02");
        send_line(rx_line, "ORA A");
        send_line(rx_line, "JZ 0900");
        send_line(rx_line, "OUT 04");
        send_line(rx_line, "CPI 0D");
        send_line(rx_line, "JNZ 0900");
        send_line(rx_line, "HLT");
        send_line(rx_line, "G 0900");
        send_char(rx_line, 'A');
        send_char(rx_line, 'B');
        send_char(rx_line, CR);
        wait for 10 ms;
        assert got_ab report "ERROR: el programa no recibio las teclas por IN 02" severity error;
        send_line(rx_line, "G 0900");
        send_char(rx_line, ESC);
        wait for 10 ms;
        assert got_esc report "ERROR: Esc no detuvo el programa" severity error;
        if led = x"30" and got_msg and got_ab and got_esc then
            report "OK: 0640H, 200 x 150 = 7530H, mensaje SAP-3 AMIBA7, IN 02 y Esc" severity note;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
