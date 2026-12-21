-- ============================================================================
-- SAP-3 : monitor serial y ensamblador de una linea para PuTTY (115200 8N1)
--
--   aaaa MNE op     ensambla en la direccion aaaa (4 digitos hex)
--                   ej: 0800 LXI SP,E000   0803 MOV A,M   0804 PUSH PSW
--   MNE op          ensambla en la direccion que muestra el indicador "aaaa>"
--   aaaa hh hh ...  escribe bytes en hexadecimal
--   aaaa            cambia la direccion actual
--   L [aaaa]        lista desensamblado (16 instrucciones)
--   D [aaaa]        muestra 64 bytes de memoria
--   R [aaaa]        CLR y ejecuta a 2 Hz desde aaaa (por omision 0800)
--   G [aaaa]        CLR y ejecuta rapido
--   S               un estado T      X  CLR y detiene
--   V               muestra los registros y las banderas
--   H o ?           ayuda
--   Avisos: "OUT 3 = xxh (ddd)" al ejecutar OUT 03, el caracter de OUT 04
--           tal cual, y "HLT en aaaa" al detenerse.
--   El ensamblador busca la instruccion en la tabla de sap3_pkg, una entrada
--   por ciclo de reloj (256 ciclos como maximo, unos 5 us).
--   Una linea se toma como bytes solo si todos sus campos tienen 2 digitos
--   hexadecimales (asi "CC 0900" es la instruccion CC y no dos bytes).
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.sap3_pkg.all;

entity sap3_monitor is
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
        -- memoria (puerto B)
        m_addr     : out std_logic_vector(15 downto 0);
        m_we       : out std_logic;
        m_din      : out byte_t;
        m_q        : in  byte_t;
        -- control de la CPU
        cmd_run    : out std_logic;
        cmd_fast   : out std_logic;
        cmd_step   : out std_logic;
        cmd_stop   : out std_logic;
        start_addr : out std_logic_vector(15 downto 0);
        -- estado y eventos de la CPU
        pc, sp     : in  std_logic_vector(15 downto 0);
        ra, rb, rc, rd, re, rh, rl : in byte_t;
        rf         : in  byte_t;                        -- S Z 0 0 0 P 0 CY
        out3_ev    : in  std_logic;
        out3       : in  byte_t;
        out4_ev    : in  std_logic;
        out4       : in  byte_t;
        hlt_ev     : in  std_logic;
        -- teclas para el programa (puerto IN 02)
        in2_data   : out byte_t;
        in2_empty  : out std_logic;
        in2_rd     : in  std_logic
    );
end entity;

architecture rtl of sap3_monitor is
    constant LINE_MAX : natural := 40;
    type buf_t  is array (0 to 47) of byte_t;
    type tok_t  is array (0 to 4) of byte_t;
    type toks_t is array (0 to 7) of tok_t;
    type tlen_t is array (0 to 7) of natural range 0 to 6;
    type obuf_t is array (0 to 63) of byte_t;
    type wb_t   is array (0 to 7) of byte_t;

    type st_t is (S_BOOT, S_IDLE, S_CHAR, S_SETTLE, S_SEND, S_PROMPT,
                  S_PARSE, S_TOK, S_EVAL, S_ASM, S_WRITE, S_ECHO,
                  S_LIST, S_LRD0, S_LRD1, S_LRD2, S_LRD3, S_LOUT,
                  S_DUMP, S_DRD, S_DRD2, S_DOUT, S_OUT4);
    signal st, ret : st_t := S_BOOT;

    -- mensajes constantes
    constant S_HELP : string :=
        CR & LF & "SAP-3 Amiba7 - Monitor y ensamblador 8085" & CR & LF &
        "  aaaa MNE op  ensambla      ej: 0800 LXI SP,E000" & CR & LF &
        "  MNE op       en la direccion del indicador" & CR & LF &
        "  aaaa hh hh   escribe bytes ej: 0900 3E 05" & CR & LF &
        "  L [aaaa] lista   D [aaaa] memoria   V registros" & CR & LF &
        "  R [aaaa] 2 Hz   G [aaaa] rapido   S paso   X reset" & CR & LF &
        "  Con el programa en marcha las teclas van a IN 02; Esc lo detiene" & CR & LF;
    constant S_ERR  : string := "ERROR (H = ayuda)" & CR & LF;
    constant S_RUN  : string := "RUN 2 Hz" & CR & LF;
    constant S_FAST : string := "RUN rapido" & CR & LF;
    constant S_STEP : string := "PASO" & CR & LF;
    constant S_RST  : string := "RESET" & CR & LF;
    constant S_ESC  : string := CR & LF & "DETENIDO (Esc)" & CR & LF;

    -- 0 = obuf, 1..6 = constantes
    signal mk   : natural range 0 to 7 := 1;
    signal midx : natural range 0 to 511 := 0;
    signal mlen : natural range 0 to 511 := 0;
    signal obuf : obuf_t := (others => x"20");
    signal cur_c : byte_t;

    function sget (s : string; i : natural) return byte_t is
    begin
        if i < s'length then
            return ch(s(s'low + i));
        end if;
        return x"20";
    end function;

    function hexv (b : byte_t) return unsigned is
    begin
        return unsigned(hex_val(b));
    end function;

    -- linea desensamblada: "aaaa: oo bb cc  MNEM OPERANDO" + CR LF  (31 caracteres)
    --   ej. "0800: 31 00 E0  LXI  SP,E000"   "0820: F5        PUSH PSW"
    function disasm (ad : std_logic_vector(15 downto 0); b0, b1, b2 : byte_t) return obuf_t is
        variable o : obuf_t := (others => x"20");
        variable e : ins_t;
        variable q : natural range 0 to 40;
    begin
        o(0) := hex_ascii(ad(15 downto 12)); o(1) := hex_ascii(ad(11 downto 8));
        o(2) := hex_ascii(ad(7 downto 4));   o(3) := hex_ascii(ad(3 downto 0));
        o(4) := ch(':');
        o(6) := hex_ascii(b0(7 downto 4)); o(7) := hex_ascii(b0(3 downto 0));
        e := ins_of(b0);
        if e.v = '0' then
            o(16) := ch('?'); o(17) := ch('?'); o(18) := ch('?');
        else
            if e.imm >= 1 then
                o(9) := hex_ascii(b1(7 downto 4)); o(10) := hex_ascii(b1(3 downto 0));
            end if;
            if e.imm = 2 then
                o(12) := hex_ascii(b2(7 downto 4)); o(13) := hex_ascii(b2(3 downto 0));
            end if;
            for i in 1 to 4 loop
                o(15 + i) := ch(e.name(i));
            end loop;
            q := 21;
            for i in 1 to 3 loop                                       -- registro o par
                if e.o1(i) /= ' ' then o(q) := ch(e.o1(i)); q := q + 1; end if;
            end loop;
            if e.o2 /= ' ' then                                        -- MOV d,s
                o(q) := ch(','); o(q + 1) := ch(e.o2); q := q + 2;
            end if;
            if e.imm /= 0 and e.o1(1) /= ' ' then                      -- MVI r,  LXI rp,
                o(q) := ch(','); q := q + 1;
            end if;
            if e.imm = 2 then                                          -- direccion o dble
                o(q) := hex_ascii(b2(7 downto 4)); o(q + 1) := hex_ascii(b2(3 downto 0));
                q := q + 2;
            end if;
            if e.imm >= 1 then
                o(q) := hex_ascii(b1(7 downto 4)); o(q + 1) := hex_ascii(b1(3 downto 0));
            end if;
        end if;
        o(29) := x"0D"; o(30) := x"0A";
        return o;
    end function;

    function ins_len (b0 : byte_t) return natural is
        variable e : ins_t;
    begin
        e := ins_of(b0);
        if e.v = '0' then return 1; end if;
        return 1 + e.imm;
    end function;

    -- linea de entrada y tokens
    signal buf   : buf_t := (others => x"20");
    signal len   : natural range 0 to LINE_MAX := 0;
    signal plen  : natural range 0 to LINE_MAX := 0;
    signal p     : natural range 0 to 47 := 0;
    signal toks  : toks_t := (others => (others => x"20"));
    signal tlen  : tlen_t := (others => 0);
    signal ntok  : natural range 0 to 8 := 0;
    signal intok : std_logic := '0';
    signal rx_char : byte_t := (others => '0');
    signal echo_c  : byte_t := (others => '0');
    signal last_cr : std_logic := '0';

    -- direcciones y escritura
    signal cur_addr : unsigned(15 downto 0) := x"0800";
    signal st_addr  : unsigned(15 downto 0) := x"0800";
    signal la       : unsigned(15 downto 0) := x"0800";   -- listado
    signal wa       : unsigned(15 downto 0) := x"0800";   -- escritura
    signal wb       : wb_t := (others => x"00");
    signal wn, wi   : natural range 0 to 8 := 0;
    signal wmode    : std_logic := '0';                   -- 0 instruccion, 1 bytes
    signal lcount   : natural range 0 to 64 := 0;
    signal ai       : natural range 0 to 255 := 0;        -- busqueda en la tabla
    signal abase    : natural range 0 to 1 := 0;
    signal anops    : natural range 0 to 7 := 0;
    signal lb0, lb1, lb2 : byte_t := (others => '0');
    signal di       : natural range 0 to 16 := 0;

    -- eventos
    signal o3_pend, h_pend : std_logic := '0';
    signal o3_val : byte_t := (others => '0');
    signal o4_wr, o4_rd, o4_empty : std_logic;
    signal o4_dout : byte_t;
    -- programa en marcha: las teclas son para la CPU (IN 02)
    signal prun    : std_logic := '0';
    signal k_wr, k_clr : std_logic := '0';
    signal k_din   : byte_t := (others => '0');
begin
    -- cola de teclas para el programa
    u_kin : entity work.fifo8
        generic map (DEPTH => 16)
        port map (clk => clk, wr => k_wr, din => k_din, rd => in2_rd, dout => in2_data,
                  empty => in2_empty, clr => k_clr);

    -- cola de caracteres de OUT 04
    u_o4 : entity work.fifo8
        generic map (DEPTH => 32)
        port map (clk => clk, wr => out4_ev, din => out4, rd => o4_rd, dout => o4_dout, empty => o4_empty);

    start_addr <= std_logic_vector(st_addr);

    -- caracter actual del mensaje
    process (mk, midx, obuf)
    begin
        case mk is
            when 0      => cur_c <= obuf(midx mod 64);
            when 1      => cur_c <= sget(S_HELP, midx);
            when 2      => cur_c <= sget(S_ERR, midx);
            when 3      => cur_c <= sget(S_RUN, midx);
            when 4      => cur_c <= sget(S_FAST, midx);
            when 5      => cur_c <= sget(S_STEP, midx);
            when 6      => cur_c <= sget(S_RST, midx);
            when others => cur_c <= sget(S_ESC, midx);
        end case;
    end process;

    process (clk)
        variable c      : byte_t;
        variable o      : obuf_t;
        variable bcd    : std_logic_vector(11 downto 0);
        variable base   : natural range 0 to 8;
        variable ad     : unsigned(15 downto 0);
        variable ok, found : boolean;
        variable nops, kk : natural range 0 to 8;
        variable v      : unsigned(15 downto 0);
        variable cmd    : byte_t;
        variable hasarg : boolean;
        variable e      : ins_t;

        procedure send (kind : natural; n : natural; r : st_t) is
        begin
            mk <= kind; mlen <= n; midx <= 0; ret <= r; st <= S_SEND;
        end procedure;

        function tok_hex (tk : tok_t; n : natural) return boolean is
        begin
            if n = 0 or n > 4 then return false; end if;
            for j in 0 to 3 loop
                if j < n and not is_hex(tk(j)) then return false; end if;
            end loop;
            return true;
        end function;

        function tok_val (tk : tok_t; n : natural) return unsigned is
            variable r : unsigned(15 downto 0) := (others => '0');
        begin
            for j in 0 to 3 loop
                if j < n then
                    r := r(11 downto 0) & hexv(tk(j));
                end if;
            end loop;
            return r;
        end function;
    begin
        if rising_edge(clk) then
            rx_rd    <= '0';
            tx_start <= '0';
            m_we     <= '0';
            o4_rd    <= '0';
            k_wr     <= '0';
            k_clr    <= '0';
            cmd_run  <= '0';
            cmd_fast <= '0';
            cmd_step <= '0';
            cmd_stop <= '0';

            if rst = '1' then
                st      <= S_BOOT;
                len     <= 0;
                o3_pend <= '0';
                h_pend  <= '0';
                last_cr <= '0';
                prun    <= '0';
                k_clr   <= '1';
            else
                case st is
                    when S_BOOT =>
                        send(1, S_HELP'length, S_PROMPT);

                    -- ---------------------------------------------- indicador "aaaa> "
                    when S_PROMPT =>
                        o := (others => x"20");
                        ad := cur_addr;
                        o(0) := hex_ascii(std_logic_vector(ad(15 downto 12)));
                        o(1) := hex_ascii(std_logic_vector(ad(11 downto 8)));
                        o(2) := hex_ascii(std_logic_vector(ad(7 downto 4)));
                        o(3) := hex_ascii(std_logic_vector(ad(3 downto 0)));
                        o(4) := ch('>');
                        obuf <= o;
                        send(0, 6, S_IDLE);

                    when S_IDLE =>
                        if o4_empty = '0' then                      -- caracter de OUT 04
                            o4_rd <= '1';
                            st    <= S_OUT4;
                        elsif o3_pend = '1' then                    -- "OUT 3 = xxh (ddd)"
                            o3_pend <= '0';
                            o := (others => x"20");
                            bcd := to_bcd(o3_val);
                            o(0) := x"0D"; o(1) := x"0A";
                            o(2) := ch('O'); o(3) := ch('U'); o(4) := ch('T'); o(6) := ch('3');
                            o(8) := ch('=');
                            o(10) := hex_ascii(o3_val(7 downto 4)); o(11) := hex_ascii(o3_val(3 downto 0));
                            o(12) := ch('h'); o(14) := ch('(');
                            o(15) := hex_ascii(bcd(11 downto 8)); o(16) := hex_ascii(bcd(7 downto 4));
                            o(17) := hex_ascii(bcd(3 downto 0)); o(18) := ch(')');
                            o(19) := x"0D"; o(20) := x"0A";
                            obuf <= o;
                            send(0, 21, S_IDLE);
                        elsif h_pend = '1' then                     -- "HLT en aaaa"
                            h_pend <= '0';
                            o := (others => x"20");
                            o(0) := x"0D"; o(1) := x"0A";
                            o(2) := ch('H'); o(3) := ch('L'); o(4) := ch('T');
                            o(6) := ch('e'); o(7) := ch('n');
                            ad := unsigned(pc) - 1;               -- direccion de la instruccion HLT
                            o(9)  := hex_ascii(std_logic_vector(ad(15 downto 12)));
                            o(10) := hex_ascii(std_logic_vector(ad(11 downto 8)));
                            o(11) := hex_ascii(std_logic_vector(ad(7 downto 4)));
                            o(12) := hex_ascii(std_logic_vector(ad(3 downto 0)));
                            o(13) := x"0D"; o(14) := x"0A";
                            obuf <= o;
                            send(0, 15, S_PROMPT);
                        elsif rx_empty = '0' and prun = '1' then
                            -- programa en marcha: la tecla es para la CPU; Esc lo detiene
                            rx_rd <= '1';
                            if rx_data = x"1B" then
                                prun     <= '0';
                                cmd_stop <= '1';
                                send(7, S_ESC'length, S_PROMPT);
                            else
                                k_din <= rx_data;
                                k_wr  <= '1';
                                st    <= S_SETTLE;
                            end if;
                        elsif rx_empty = '0' then
                            rx_char <= rx_data;
                            rx_rd   <= '1';
                            st      <= S_CHAR;
                        end if;

                    when S_OUT4 =>
                        o := (others => x"20");
                        o(0) := o4_dout;
                        obuf <= o;
                        send(0, 1, S_SETTLE);

                    -- ---------------------------------------------- edicion de linea
                    when S_CHAR =>
                        c  := to_upper(rx_char);
                        st <= S_SETTLE;
                        o  := (others => x"20");
                        if c = x"0D" or (c = x"0A" and last_cr = '0') then
                            o(0) := x"0D"; o(1) := x"0A";
                            obuf <= o;
                            send(0, 2, S_PARSE);
                        elsif c = x"08" or c = x"7F" then
                            if len > 0 then
                                len <= len - 1;
                                o(0) := x"08"; o(1) := x"20"; o(2) := x"08";
                                obuf <= o;
                                send(0, 3, S_SETTLE);
                            end if;
                        elsif unsigned(c) >= 32 and unsigned(c) < 127 then
                            if len < LINE_MAX then
                                buf(len) <= c;
                                len      <= len + 1;
                                o(0)     := c;
                                obuf     <= o;
                                send(0, 1, S_SETTLE);
                            end if;
                        end if;
                        if c = x"0D" then last_cr <= '1'; else last_cr <= '0'; end if;

                    when S_SETTLE =>
                        st <= S_IDLE;

                    when S_SEND =>
                        if tx_busy = '0' then
                            tx_data  <= cur_c;
                            tx_start <= '1';
                            if midx + 1 >= mlen then
                                st <= ret;
                            else
                                midx <= midx + 1;
                            end if;
                        end if;

                    -- ---------------------------------------------- separar en tokens
                    when S_PARSE =>
                        plen  <= len;
                        len   <= 0;
                        p     <= 0;
                        ntok  <= 0;
                        intok <= '0';
                        toks  <= (others => (others => x"20"));
                        tlen  <= (others => 0);
                        st    <= S_TOK;

                    when S_TOK =>
                        if p >= plen then
                            if intok = '1' then ntok <= ntok + 1; end if;
                            st <= S_EVAL;
                        else
                            c := buf(p);
                            p <= p + 1;
                            if c = x"20" or c = ch(',') or c = ch(':') or c = x"09" then
                                if intok = '1' then
                                    intok <= '0';
                                    ntok  <= ntok + 1;
                                end if;
                            elsif ntok < 8 then
                                intok <= '1';
                                if tlen(ntok) < 5 then
                                    toks(ntok)(tlen(ntok)) <= c;
                                    tlen(ntok) <= tlen(ntok) + 1;
                                else
                                    tlen(ntok) <= 6;          -- demasiado largo
                                end if;
                            end if;
                        end if;

                    -- ---------------------------------------------- interpretar
                    when S_EVAL =>
                        cmd    := toks(0)(0);
                        hasarg := ntok >= 2 and tok_hex(toks(1), tlen(1));
                        v      := tok_val(toks(1), tlen(1));
                        if ntok = 0 then
                            st <= S_PROMPT;
                        elsif tlen(0) = 1 and (cmd = ch('H') or cmd = ch('?')) then
                            send(1, S_HELP'length, S_PROMPT);
                        elsif tlen(0) = 1 and cmd = ch('L') then
                            if hasarg then la <= v; end if;
                            lcount <= 16;
                            st     <= S_LIST;
                        elsif tlen(0) = 1 and cmd = ch('D') then
                            if hasarg then la <= v; else la <= cur_addr; end if;
                            lcount <= 4;
                            st     <= S_DUMP;
                        elsif tlen(0) = 1 and cmd = ch('R') then
                            if hasarg then st_addr <= v; end if;
                            cmd_run <= '1';
                            prun <= '1'; k_clr <= '1';
                            send(3, S_RUN'length, S_PROMPT);
                        elsif tlen(0) = 1 and cmd = ch('G') then
                            if hasarg then st_addr <= v; end if;
                            cmd_fast <= '1';
                            prun <= '1'; k_clr <= '1';
                            send(4, S_FAST'length, S_PROMPT);
                        elsif tlen(0) = 1 and cmd = ch('S') then
                            cmd_step <= '1';
                            prun <= '0';
                            send(5, S_STEP'length, S_PROMPT);
                        elsif tlen(0) = 1 and cmd = ch('X') then
                            cmd_stop <= '1';
                            prun <= '0';
                            send(6, S_RST'length, S_PROMPT);
                        elsif tlen(0) = 1 and cmd = ch('V') then
                            -- "PC=0806 SP=E000 A=0C B=0C C=07 D=00 E=00 H=06 L=40 SZPC=0111"
                            o := (others => x"20");
                            o(0) := ch('P'); o(1) := ch('C'); o(2) := ch('=');
                            o(3) := hex_ascii(pc(15 downto 12)); o(4) := hex_ascii(pc(11 downto 8));
                            o(5) := hex_ascii(pc(7 downto 4));   o(6) := hex_ascii(pc(3 downto 0));
                            o(8) := ch('S'); o(9) := ch('P'); o(10) := ch('=');
                            o(11) := hex_ascii(sp(15 downto 12)); o(12) := hex_ascii(sp(11 downto 8));
                            o(13) := hex_ascii(sp(7 downto 4));   o(14) := hex_ascii(sp(3 downto 0));
                            o(16) := ch('A'); o(17) := ch('='); o(18) := hex_ascii(ra(7 downto 4)); o(19) := hex_ascii(ra(3 downto 0));
                            o(21) := ch('B'); o(22) := ch('='); o(23) := hex_ascii(rb(7 downto 4)); o(24) := hex_ascii(rb(3 downto 0));
                            o(26) := ch('C'); o(27) := ch('='); o(28) := hex_ascii(rc(7 downto 4)); o(29) := hex_ascii(rc(3 downto 0));
                            o(31) := ch('D'); o(32) := ch('='); o(33) := hex_ascii(rd(7 downto 4)); o(34) := hex_ascii(rd(3 downto 0));
                            o(36) := ch('E'); o(37) := ch('='); o(38) := hex_ascii(re(7 downto 4)); o(39) := hex_ascii(re(3 downto 0));
                            o(41) := ch('H'); o(42) := ch('='); o(43) := hex_ascii(rh(7 downto 4)); o(44) := hex_ascii(rh(3 downto 0));
                            o(46) := ch('L'); o(47) := ch('='); o(48) := hex_ascii(rl(7 downto 4)); o(49) := hex_ascii(rl(3 downto 0));
                            o(51) := ch('S'); o(52) := ch('Z'); o(53) := ch('P'); o(54) := ch('C'); o(55) := ch('=');
                            if rf(7) = '1' then o(56) := ch('1'); else o(56) := ch('0'); end if;
                            if rf(6) = '1' then o(57) := ch('1'); else o(57) := ch('0'); end if;
                            if rf(2) = '1' then o(58) := ch('1'); else o(58) := ch('0'); end if;
                            if rf(0) = '1' then o(59) := ch('1'); else o(59) := ch('0'); end if;
                            o(60) := x"0D"; o(61) := x"0A";
                            obuf <= o;
                            send(0, 62, S_PROMPT);
                        else
                            -- ensamblar o escribir bytes
                            if tlen(0) = 4 and tok_hex(toks(0), 4) then
                                ad := tok_val(toks(0), 4); base := 1;
                            else
                                ad := cur_addr; base := 0;
                            end if;
                            wa <= ad;
                            ok := true;
                            if ntok = base then
                                cur_addr <= ad;                    -- solo cambia la direccion
                                st <= S_PROMPT;
                            else
                                -- todos los campos de 2 digitos hex: bytes
                                ok := true;
                                kk := 0;
                                for j in 0 to 7 loop
                                    if j >= base and j < ntok then
                                        if tlen(j) = 2 and tok_hex(toks(j), 2) then
                                            v := tok_val(toks(j), 2);
                                            wb(kk) <= std_logic_vector(v(7 downto 0));
                                            kk := kk + 1;
                                        else
                                            ok := false;
                                        end if;
                                    end if;
                                end loop;
                                if ok then
                                    wn <= kk; wi <= 0; wmode <= '1'; st <= S_WRITE;
                                elsif ntok - base - 1 > 3 or tlen(base) < 2 or tlen(base) > 4 then
                                    send(2, S_ERR'length, S_PROMPT);
                                else
                                    -- mnemonico: busqueda secuencial en la tabla
                                    abase <= base;
                                    anops <= ntok - base - 1;
                                    ai    <= 0;
                                    st    <= S_ASM;
                                end if;
                            end if;
                        end if;

                    -- ---------------------------------------------- ensamblador (una entrada por ciclo)
                    when S_ASM =>
                        e  := TABLE(ai);
                        ok := e.v = '1';
                        for j in 1 to 4 loop
                            if toks(abase)(j - 1) /= ch(e.name(j)) then ok := false; end if;
                        end loop;
                        kk := 0;
                        if e.o1(1) /= ' ' then kk := kk + 1; end if;
                        if e.o2 /= ' ' then kk := kk + 1; end if;
                        if e.imm /= 0 then kk := kk + 1; end if;
                        if kk /= anops then ok := false; end if;
                        kk := abase + 1;                          -- primer operando
                        if e.o1(1) /= ' ' then
                            if tlen(kk) > 3 then ok := false; end if;
                            for j in 1 to 3 loop
                                if toks(kk)(j - 1) /= ch(e.o1(j)) then ok := false; end if;
                            end loop;
                            kk := kk + 1;
                        end if;
                        if e.o2 /= ' ' then
                            if tlen(kk) /= 1 or toks(kk)(0) /= ch(e.o2) then ok := false; end if;
                            kk := kk + 1;
                        end if;
                        if e.imm = 1 then
                            if tlen(kk) > 2 or not tok_hex(toks(kk), tlen(kk)) then ok := false; end if;
                        elsif e.imm = 2 then
                            if not tok_hex(toks(kk), tlen(kk)) then ok := false; end if;
                        end if;
                        if ok then
                            wb(0) <= std_logic_vector(to_unsigned(ai, 8));
                            v := tok_val(toks(kk), tlen(kk));
                            wb(1) <= std_logic_vector(v(7 downto 0));
                            wb(2) <= std_logic_vector(v(15 downto 8));
                            wn <= 1 + e.imm; wi <= 0; wmode <= '0';
                            st <= S_WRITE;
                        elsif ai = 255 then
                            send(2, S_ERR'length, S_PROMPT);
                        else
                            ai <= ai + 1;
                        end if;

                    -- ---------------------------------------------- escritura en memoria
                    when S_WRITE =>
                        if wi < wn then
                            m_addr <= std_logic_vector(wa + wi);
                            m_din  <= wb(wi);
                            m_we   <= '1';
                            wi     <= wi + 1;
                        else
                            cmd_stop <= '1';                      -- detiene la CPU
                            prun     <= '0';
                            cur_addr <= wa + wn;
                            st <= S_ECHO;
                        end if;

                    when S_ECHO =>
                        if wmode = '0' then
                            o := disasm(std_logic_vector(wa), wb(0), wb(1), wb(2));
                            obuf <= o;
                            send(0, 31, S_PROMPT);
                        else
                            o := (others => x"20");
                            o(0) := hex_ascii(std_logic_vector(wa(15 downto 12)));
                            o(1) := hex_ascii(std_logic_vector(wa(11 downto 8)));
                            o(2) := hex_ascii(std_logic_vector(wa(7 downto 4)));
                            o(3) := hex_ascii(std_logic_vector(wa(3 downto 0)));
                            o(4) := ch(':');
                            for j in 0 to 7 loop
                                if j < wn then
                                    o(6 + 3 * j) := hex_ascii(wb(j)(7 downto 4));
                                    o(7 + 3 * j) := hex_ascii(wb(j)(3 downto 0));
                                end if;
                            end loop;
                            o(30) := x"0D"; o(31) := x"0A";
                            obuf <= o;
                            send(0, 32, S_PROMPT);
                        end if;

                    -- ---------------------------------------------- L: listado
                    when S_LIST =>
                        if lcount = 0 then
                            st <= S_PROMPT;
                        else
                            m_addr <= std_logic_vector(la);
                            st <= S_LRD0;
                        end if;
                    when S_LRD0 =>                                -- espera el dato
                        m_addr <= std_logic_vector(la + 1);
                        st <= S_LRD1;
                    when S_LRD1 =>
                        lb0    <= m_q;                            -- byte en la
                        m_addr <= std_logic_vector(la + 2);
                        st <= S_LRD2;
                    when S_LRD2 =>
                        lb1 <= m_q;                               -- byte en la+1
                        st  <= S_LRD3;
                    when S_LRD3 =>
                        lb2 <= m_q;                               -- byte en la+2
                        st  <= S_LOUT;
                    when S_LOUT =>
                        o := disasm(std_logic_vector(la), lb0, lb1, lb2);
                        obuf   <= o;
                        la     <= la + ins_len(lb0);
                        lcount <= lcount - 1;
                        send(0, 31, S_LIST);

                    -- ---------------------------------------------- D: memoria
                    when S_DUMP =>
                        if lcount = 0 then
                            st <= S_PROMPT;
                        else
                            o := (others => x"20");
                            o(0) := hex_ascii(std_logic_vector(la(15 downto 12)));
                            o(1) := hex_ascii(std_logic_vector(la(11 downto 8)));
                            o(2) := hex_ascii(std_logic_vector(la(7 downto 4)));
                            o(3) := hex_ascii(std_logic_vector(la(3 downto 0)));
                            o(4) := ch(':');
                            o(54) := x"0D"; o(55) := x"0A";
                            obuf <= o;
                            di   <= 0;
                            m_addr <= std_logic_vector(la);
                            st <= S_DRD;
                        end if;
                    when S_DRD =>                                 -- espera el dato
                        st <= S_DRD2;
                    when S_DRD2 =>
                        obuf(6 + 3 * di) <= hex_ascii(m_q(7 downto 4));
                        obuf(7 + 3 * di) <= hex_ascii(m_q(3 downto 0));
                        if di = 15 then
                            la     <= la + 16;
                            lcount <= lcount - 1;
                            st     <= S_DOUT;
                        else
                            di     <= di + 1;
                            m_addr <= std_logic_vector(la + di + 1);
                            st     <= S_DRD;
                        end if;
                    when S_DOUT =>
                        send(0, 56, S_DUMP);
                end case;
            end if;

            -- eventos de la CPU
            if out3_ev = '1' then
                o3_pend <= '1';
                o3_val  <= out3;
            end if;
            if hlt_ev = '1' then
                h_pend <= '1';
                prun   <= '0';
            end if;
        end if;
    end process;
end architecture;
