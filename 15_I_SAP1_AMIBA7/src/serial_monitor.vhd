-- ============================================================================
-- Monitor serial para PuTTY (115200 8N1)
--
-- Acepta lineas en ensamblador SAP-1 (no distingue mayusculas/minusculas):
--     <dir> <MNEMONICO> [operando]     ej:  0 LDA 9     3 SUB C     4 OUT
--     <dir> <dato hex>                 ej:  9 10        A 14h
-- Comandos de una letra:
--     L  lista la RAM desensamblada      R  CLR + ejecutar a 2 Hz
--     G  CLR + ejecutar rapido           S  un paso de reloj
--     X  CLR y detener                   H o ?  ayuda
-- La CPU manda de vuelta "OUT = xxh (ddd)" al ejecutar OUT y avisa al llegar a HLT.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

entity serial_monitor is
    port (
        clk        : in  std_logic;
        rst        : in  std_logic;
        -- FIFO de recepcion
        rx_data    : in  byte_t;
        rx_empty   : in  std_logic;
        rx_rd      : out std_logic;
        -- transmisor
        tx_data    : out byte_t;
        tx_start   : out std_logic;
        tx_busy    : in  std_logic;
        -- RAM del SAP-1
        ram_we     : out std_logic;
        ram_waddr  : out std_logic_vector(3 downto 0);
        ram_wdata  : out byte_t;
        ram_raddr  : out std_logic_vector(3 downto 0);
        ram_rdata  : in  byte_t;
        -- control de la CPU (pulsos)
        cmd_run    : out std_logic;
        cmd_fast   : out std_logic;
        cmd_step   : out std_logic;
        cmd_stop   : out std_logic;
        -- eventos de la CPU
        out_event  : in  std_logic;
        out_value  : in  byte_t;
        hlt_event  : in  std_logic
    );
end entity;

architecture rtl of serial_monitor is
    constant LINE_MAX : natural := 20;
    type buf_t is array (0 to 31) of byte_t;
    type tok_t is array (0 to 2) of byte_t;

    type st_t is (S_BOOT, S_IDLE, S_CHAR, S_SETTLE, S_SEND,
                  S_PARSE, S_P_SKIP0, S_P_FIRST, S_P_SEP, S_P_SKIP1, S_P_TOK,
                  S_P_EVAL, S_P_SKIP2, S_P_OPER, S_WRITE, S_LIST_NEXT);
    type msg_t is (M_ECHO, M_CRLF, M_BS, M_OK, M_ERR, M_PROMPT, M_HELP,
                   M_RUN, M_FAST, M_STEP, M_RESET, M_LIST, M_OUT, M_HLT);

    constant S_OK     : string := "OK" & CR & LF & "> ";
    constant S_ERR    : string := "ERROR (H = ayuda)" & CR & LF & "> ";
    constant S_PROMPT : string := "> ";
    constant S_RUN    : string := "RUN 2 Hz" & CR & LF & "> ";
    constant S_FAST   : string := "RUN rapido" & CR & LF & "> ";
    constant S_STEP   : string := "PASO" & CR & LF & "> ";
    constant S_RESET  : string := "RESET" & CR & LF & "> ";
    constant S_HLT    : string := "HLT - programa terminado" & CR & LF & "> ";
    constant S_HELP   : string :=
        CR & LF & "SAP-1 Amiba7 - Monitor serial" & CR & LF &
        "  d MNE o  instruccion  ej: 0 LDA 9" & CR & LF &
        "  d hh     dato         ej: 9 10" & CR & LF &
        "  L lista  R ejecuta  G rapido" & CR & LF &
        "  S paso   X reset    H ayuda" & CR & LF & "> ";

    function sget (s : string; i : natural) return byte_t is
    begin
        if i < s'length then
            return ch(s(s'low + i));
        end if;
        return x"00";
    end function;

    function slast (s : string; i : natural) return boolean is
    begin
        return i >= s'length - 1;
    end function;

    function is_c (b : byte_t; c : character) return boolean is
    begin
        return b = ch(c);
    end function;

    signal st, ret  : st_t := S_BOOT;
    signal msg      : msg_t := M_HELP;
    signal midx     : natural range 0 to 511 := 0;
    signal cur_c    : byte_t;
    signal cur_last : boolean;

    signal buf      : buf_t := (others => x"20");
    signal len      : natural range 0 to LINE_MAX := 0;
    signal plen     : natural range 0 to LINE_MAX := 0;
    signal p        : natural range 0 to 31 := 0;
    signal tok      : tok_t := (others => x"00");
    signal tokl     : natural range 0 to 3 := 0;
    signal echo_c   : byte_t := x"00";
    signal last_cr  : std_logic := '0';
    signal rx_char  : byte_t := (others => '0');

    signal addr     : std_logic_vector(3 downto 0) := (others => '0');
    signal op       : std_logic_vector(3 downto 0) := (others => '0');
    signal wbyte    : byte_t := (others => '0');
    signal laddr    : unsigned(3 downto 0) := (others => '0');

    signal out_pend : std_logic := '0';
    signal hlt_pend : std_logic := '0';
    signal out_val  : byte_t := (others => '0');
begin
    ram_raddr <= std_logic_vector(laddr);
    ram_waddr <= addr;
    ram_wdata <= wbyte;

    -- ---------------------------------------------------------------------
    -- Generador de caracteres del mensaje actual
    -- ---------------------------------------------------------------------
    process (msg, midx, echo_c, laddr, ram_rdata, out_val)
        variable bcd : std_logic_vector(11 downto 0);
        variable opc : std_logic_vector(3 downto 0);
    begin
        cur_c    <= x"00";
        cur_last <= true;
        bcd      := to_bcd(out_val);
        opc      := ram_rdata(7 downto 4);
        case msg is
            when M_ECHO   => cur_c <= echo_c;              cur_last <= true;
            when M_CRLF   =>
                if midx = 0 then cur_c <= x"0D"; else cur_c <= x"0A"; end if;
                cur_last <= midx >= 1;
            when M_BS     =>
                if midx = 1 then cur_c <= x"20"; else cur_c <= x"08"; end if;
                cur_last <= midx >= 2;
            when M_OK     => cur_c <= sget(S_OK, midx);     cur_last <= slast(S_OK, midx);
            when M_ERR    => cur_c <= sget(S_ERR, midx);    cur_last <= slast(S_ERR, midx);
            when M_PROMPT => cur_c <= sget(S_PROMPT, midx); cur_last <= slast(S_PROMPT, midx);
            when M_HELP   => cur_c <= sget(S_HELP, midx);   cur_last <= slast(S_HELP, midx);
            when M_RUN    => cur_c <= sget(S_RUN, midx);    cur_last <= slast(S_RUN, midx);
            when M_FAST   => cur_c <= sget(S_FAST, midx);   cur_last <= slast(S_FAST, midx);
            when M_STEP   => cur_c <= sget(S_STEP, midx);   cur_last <= slast(S_STEP, midx);
            when M_RESET  => cur_c <= sget(S_RESET, midx);  cur_last <= slast(S_RESET, midx);
            when M_HLT    => cur_c <= sget(S_HLT, midx);    cur_last <= slast(S_HLT, midx);
            when M_LIST   =>                    -- "a: hh  MNE o" CR LF
                cur_last <= false;
                case midx is
                    when 0      => cur_c <= hex_ascii(std_logic_vector(laddr));
                    when 1      => cur_c <= ch(':');
                    when 3      => cur_c <= hex_ascii(ram_rdata(7 downto 4));
                    when 4      => cur_c <= hex_ascii(ram_rdata(3 downto 0));
                    when 7      => cur_c <= mnem_char(opc, 0);
                    when 8      => cur_c <= mnem_char(opc, 1);
                    when 9      => cur_c <= mnem_char(opc, 2);
                    when 11     =>
                        if has_operand(opc) then
                            cur_c <= hex_ascii(ram_rdata(3 downto 0));
                        else
                            cur_c <= x"20";
                        end if;
                    when 12     => cur_c <= x"0D";
                    when 13     => cur_c <= x"0A"; cur_last <= true;
                    when others => cur_c <= x"20";
                end case;
            when M_OUT    =>                    -- CR LF "OUT = hhh (ddd)" CR LF "> "
                cur_last <= false;
                case midx is
                    when 0      => cur_c <= x"0D";
                    when 1      => cur_c <= x"0A";
                    when 2      => cur_c <= ch('O');
                    when 3      => cur_c <= ch('U');
                    when 4      => cur_c <= ch('T');
                    when 6      => cur_c <= ch('=');
                    when 8      => cur_c <= hex_ascii(out_val(7 downto 4));
                    when 9      => cur_c <= hex_ascii(out_val(3 downto 0));
                    when 10     => cur_c <= ch('h');
                    when 12     => cur_c <= ch('(');
                    when 13     => cur_c <= hex_ascii(bcd(11 downto 8));
                    when 14     => cur_c <= hex_ascii(bcd(7 downto 4));
                    when 15     => cur_c <= hex_ascii(bcd(3 downto 0));
                    when 16     => cur_c <= ch(')');
                    when 17     => cur_c <= x"0D";
                    when 18     => cur_c <= x"0A";
                    when 19     => cur_c <= ch('>');
                    when 20     => cur_c <= x"20"; cur_last <= true;
                    when others => cur_c <= x"20";
                end case;
        end case;
    end process;

    -- ---------------------------------------------------------------------
    -- Maquina de estados principal
    -- ---------------------------------------------------------------------
    process (clk)
        variable c : byte_t;

        procedure send (m : msg_t; r : st_t) is
        begin
            msg  <= m;
            midx <= 0;
            ret  <= r;
            st   <= S_SEND;
        end procedure;
    begin
        if rising_edge(clk) then
            rx_rd    <= '0';
            tx_start <= '0';
            ram_we   <= '0';
            cmd_run  <= '0';
            cmd_fast <= '0';
            cmd_step <= '0';
            cmd_stop <= '0';

            if rst = '1' then
                st       <= S_BOOT;
                len      <= 0;
                out_pend <= '0';
                hlt_pend <= '0';
                last_cr  <= '0';
            else
                case st is
                    when S_BOOT =>
                        send(M_HELP, S_IDLE);

                    when S_IDLE =>
                        if out_pend = '1' then
                            out_pend <= '0';
                            send(M_OUT, S_IDLE);
                        elsif hlt_pend = '1' then
                            hlt_pend <= '0';
                            send(M_HLT, S_IDLE);
                        elsif rx_empty = '0' then
                            rx_char <= rx_data;      -- 1) guardar el caracter
                            rx_rd   <= '1';          --    y avanzar la FIFO
                            st      <= S_CHAR;
                        end if;

                    when S_CHAR =>                   -- 2) procesarlo
                            c  := to_upper(rx_char);
                            st <= S_SETTLE;
                            if c = x"0D" or (c = x"0A" and last_cr = '0') then
                                send(M_CRLF, S_PARSE);
                            elsif c = x"08" or c = x"7F" then
                                if len > 0 then
                                    len <= len - 1;
                                    send(M_BS, S_SETTLE);
                                end if;
                            elsif unsigned(c) >= 32 and unsigned(c) < 127 then
                                if len < LINE_MAX then
                                    buf(len) <= c;
                                    len      <= len + 1;
                                    echo_c   <= c;
                                    send(M_ECHO, S_SETTLE);
                                end if;
                            end if;
                            if c = x"0D" then last_cr <= '1'; else last_cr <= '0'; end if;

                    when S_SETTLE =>               -- espera a que avance la FIFO
                        st <= S_IDLE;

                    when S_SEND =>
                        if tx_busy = '0' then
                            tx_data  <= cur_c;
                            tx_start <= '1';
                            if cur_last then
                                st <= ret;
                            else
                                midx <= midx + 1;
                            end if;
                        end if;

                    -- ------------------------- analizador -------------------
                    when S_PARSE =>
                        plen <= len;
                        len  <= 0;
                        p    <= 0;
                        st   <= S_P_SKIP0;

                    when S_P_SKIP0 =>
                        if p < plen and is_c(buf(p), ' ') then
                            p <= p + 1;
                        else
                            st <= S_P_FIRST;
                        end if;

                    when S_P_FIRST =>
                        if p >= plen then
                            send(M_PROMPT, S_IDLE);
                        elsif p + 1 = plen or is_c(buf(p + 1), ' ') or is_c(buf(p + 1), ':') then
                            -- token de una sola letra: comando o direccion
                            c := buf(p);
                            if is_c(c, 'L') then
                                laddr <= (others => '0');
                                send(M_LIST, S_LIST_NEXT);
                            elsif is_c(c, 'R') then
                                cmd_run <= '1';  send(M_RUN, S_IDLE);
                            elsif is_c(c, 'G') then
                                cmd_fast <= '1'; send(M_FAST, S_IDLE);
                            elsif is_c(c, 'S') then
                                cmd_step <= '1'; send(M_STEP, S_IDLE);
                            elsif is_c(c, 'X') then
                                cmd_stop <= '1'; send(M_RESET, S_IDLE);
                            elsif is_c(c, 'H') or is_c(c, '?') then
                                send(M_HELP, S_IDLE);
                            elsif is_hex(c) and p + 1 < plen then
                                addr <= hex_val(c);
                                p    <= p + 1;
                                st   <= S_P_SEP;
                            else
                                send(M_ERR, S_IDLE);
                            end if;
                        else
                            send(M_ERR, S_IDLE);
                        end if;

                    when S_P_SEP =>
                        if p < plen and (is_c(buf(p), ' ') or is_c(buf(p), ':')) then
                            st <= S_P_SKIP1;
                        else
                            send(M_ERR, S_IDLE);
                        end if;

                    when S_P_SKIP1 =>
                        if p < plen and (is_c(buf(p), ' ') or is_c(buf(p), ':')) then
                            p <= p + 1;
                        else
                            tokl <= 0;
                            st   <= S_P_TOK;
                        end if;

                    when S_P_TOK =>
                        if p < plen and not is_c(buf(p), ' ') then
                            if tokl = 3 then
                                send(M_ERR, S_IDLE);
                            else
                                tok(tokl) <= buf(p);
                                tokl      <= tokl + 1;
                                p         <= p + 1;
                            end if;
                        else
                            st <= S_P_EVAL;
                        end if;

                    when S_P_EVAL =>
                        if tokl = 3 and is_c(tok(0), 'L') and is_c(tok(1), 'D') and is_c(tok(2), 'A') then
                            op <= "0000"; st <= S_P_SKIP2;
                        elsif tokl = 3 and is_c(tok(0), 'A') and is_c(tok(1), 'D') and is_c(tok(2), 'D') then
                            op <= "0001"; st <= S_P_SKIP2;
                        elsif tokl = 3 and is_c(tok(0), 'S') and is_c(tok(1), 'U') and is_c(tok(2), 'B') then
                            op <= "0010"; st <= S_P_SKIP2;
                        elsif tokl = 3 and is_c(tok(0), 'O') and is_c(tok(1), 'U') and is_c(tok(2), 'T') then
                            wbyte <= x"E0"; st <= S_WRITE;
                        elsif tokl = 3 and is_c(tok(0), 'H') and is_c(tok(1), 'L') and is_c(tok(2), 'T') then
                            wbyte <= x"F0"; st <= S_WRITE;
                        elsif tokl = 1 and is_hex(tok(0)) then
                            wbyte <= "0000" & hex_val(tok(0)); st <= S_WRITE;
                        elsif (tokl = 2 or (tokl = 3 and is_c(tok(2), 'H')))
                              and is_hex(tok(0)) and is_hex(tok(1)) then
                            wbyte <= hex_val(tok(0)) & hex_val(tok(1)); st <= S_WRITE;
                        else
                            send(M_ERR, S_IDLE);
                        end if;

                    when S_P_SKIP2 =>
                        if p < plen and is_c(buf(p), ' ') then
                            p <= p + 1;
                        else
                            st <= S_P_OPER;
                        end if;

                    when S_P_OPER =>
                        if p < plen and is_hex(buf(p)) then
                            wbyte <= op & hex_val(buf(p));
                            st    <= S_WRITE;
                        else
                            send(M_ERR, S_IDLE);
                        end if;

                    when S_WRITE =>
                        ram_we   <= '1';
                        cmd_stop <= '1';          -- detiene la CPU al modificar la RAM
                        send(M_OK, S_IDLE);

                    when S_LIST_NEXT =>
                        if laddr = 15 then
                            send(M_PROMPT, S_IDLE);
                        else
                            laddr <= laddr + 1;
                            send(M_LIST, S_LIST_NEXT);
                        end if;
                end case;
            end if;

            -- eventos de la CPU (tienen prioridad sobre el borrado)
            if out_event = '1' then
                out_pend <= '1';
                out_val  <= out_value;
            end if;
            if hlt_event = '1' then
                hlt_pend <= '1';
            end if;
        end if;
    end process;
end architecture;
