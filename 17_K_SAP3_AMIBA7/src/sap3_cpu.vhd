-- ============================================================================
-- SAP-3 : CPU (Malvino & Brown, cap. 12, compatible con el 8085)
--   Registros: PC, SP, MAR (16 bits), MDR, IR, A, B, C, D, E, H, L (8 bits)
--   Pares: BC, DE, HL (apuntador a memoria M) y SP.   PSW = A y F.
--   F = S Z 0 0 0 P 0 CY  (Fig. 12-5 del libro)
--   Puertos: IN 01 = interruptores, IN 02 = tecla de PuTTY (00H si no hay),
--            OUT 03 = LEDs / displays, OUT 04 = caracter a la terminal (PuTTY)
--
--   Cada pulso en es un estado T. Busqueda: T1 MAR<-PC, T2 PC<-PC+1,
--   T3 IR<-M. Desde T4 cada clase de instruccion sigue su secuencia y dura los
--   estados T del apendice 6 (4, 5, 6, 7, 10, 12, 13, 16 o 18; los saltos,
--   llamadas y retornos condicionales duran menos si no se cumplen).
--   Es identica estado por estado al modelo tools/sap3ref.py.
--   Los estados se escriben en variables y al final se copian a las senales.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;
use work.sap3_pkg.all;

entity sap3_cpu is
    port (
        clk        : in  std_logic;
        clr        : in  std_logic;
        en         : in  std_logic;                      -- un estado T
        start_addr : in  std_logic_vector(15 downto 0);  -- PC despues de CLR
        sw_in      : in  std_logic_vector(7 downto 0);   -- puerto de entrada 1
        in2_data   : in  std_logic_vector(7 downto 0);   -- puerto de entrada 2: tecla recibida
        in2_empty  : in  std_logic;                      -- '1' si no hay tecla
        in2_rd     : out std_logic;                      -- pulso: tecla leida
        -- memoria (puerto A)
        mem_addr   : out std_logic_vector(15 downto 0);
        mem_q      : in  std_logic_vector(7 downto 0);
        mem_we     : out std_logic;
        mem_din    : out std_logic_vector(7 downto 0);
        -- estado visible
        pc_o       : out std_logic_vector(15 downto 0);
        sp_o       : out std_logic_vector(15 downto 0);
        t_o        : out std_logic_vector(4 downto 0);
        ir_o       : out std_logic_vector(7 downto 0);
        a_o, b_o, c_o, d_o, e_o, h_o, l_o : out std_logic_vector(7 downto 0);
        f_o        : out std_logic_vector(7 downto 0);   -- S Z 0 0 0 P 0 CY
        halted     : out std_logic;
        -- puertos de salida
        out3       : out std_logic_vector(7 downto 0);
        out3_ev    : out std_logic;                       -- pulso al ejecutar OUT 03
        out4_ev    : out std_logic;                       -- pulso al ejecutar OUT 04
        out4_data  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of sap3_cpu is
    type regs_t is array (0 to 7) of byte_t;          -- 0 B 1 C 2 D 3 E 4 H 5 L (6 -) 7 A

    signal rg          : regs_t := (others => (others => '0'));
    signal pc, sp, mar : unsigned(15 downto 0) := (others => '0');
    signal mdr, ir     : byte_t := (others => '0');
    signal lo, hi      : byte_t := (others => '0');
    signal fs, fz, fp, fcy : std_logic := '0';
    signal t           : natural range 1 to 18 := 1;
    signal halt        : std_logic := '0';
    signal take        : std_logic := '1';
    signal we          : std_logic := '0';
    signal o3          : byte_t := (others => '0');
    signal o3e, o4e    : std_logic := '0';
    signal i2r         : std_logic := '0';
    signal o4d         : byte_t := (others => '0');

    -- une dos bytes en 16 bits (alto & bajo); se usa en lugar de "&" porque con
    -- regs_t y lcd_line_t visibles el operador "&" de dos bytes es ambiguo
    function cat16 (h, l : byte_t) return unsigned is
        variable v : std_logic_vector(15 downto 0);
    begin
        v(15 downto 8) := h;
        v(7 downto 0)  := l;
        return unsigned(v);
    end function;

    function parity (v : byte_t) return std_logic is
        variable x : std_logic := '0';
    begin
        for i in 0 to 7 loop
            x := x xor v(i);
        end loop;
        return not x;                                   -- 1 = numero par de unos
    end function;
begin
    process (clk)
        variable r      : regs_t;
        variable vpc, vsp, vmar, addr, w : unsigned(15 downto 0);
        variable vmdr, vir, vlo, vhi, a, b, res : byte_t;
        variable vs, vz, vp, vcy, vtake, vhalt, cnd : std_logic;
        variable vt     : natural range 1 to 18;
        variable fin    : boolean;
        variable k      : natural range 0 to 23;
        variable pp     : natural range 0 to 3;
        variable cc     : natural range 0 to 7;
        variable dd, ss : natural range 0 to 7;
        variable x9     : unsigned(8 downto 0);
        variable x17    : unsigned(16 downto 0);
        variable vwe, vo3e, vo4e, vi2r : std_logic;
        variable vo3, vo4 : byte_t;

        procedure set_szp (v : in byte_t) is
        begin
            vs := v(7);
            if v = x"00" then vz := '1'; else vz := '0'; end if;
            vp := parity(v);
        end procedure;

        -- par de registros 0 BC, 1 DE, 2 HL, 3 SP
        procedure get_pair (n : in natural; v : out unsigned(15 downto 0)) is
        begin
            case n is
                when 0      => v := cat16(r(0), r(1));
                when 1      => v := cat16(r(2), r(3));
                when 2      => v := cat16(r(4), r(5));
                when others => v := vsp;
            end case;
        end procedure;

        procedure set_pair (n : in natural; v : in unsigned(15 downto 0)) is
        begin
            case n is
                when 0      => r(0) := std_logic_vector(v(15 downto 8)); r(1) := std_logic_vector(v(7 downto 0));
                when 1      => r(2) := std_logic_vector(v(15 downto 8)); r(3) := std_logic_vector(v(7 downto 0));
                when 2      => r(4) := std_logic_vector(v(15 downto 8)); r(5) := std_logic_vector(v(7 downto 0));
                when others => vsp := v;
            end case;
        end procedure;

        -- ALU: 0 ADD 1 ADC 2 SUB 3 SBB 4 ANA 5 XRA 6 ORA 7 CMP
        procedure alu (f : in natural; bv : in byte_t) is
            variable av : unsigned(8 downto 0);
            variable bb : unsigned(8 downto 0);
            variable ci : unsigned(8 downto 0);
        begin
            av := unsigned('0' & r(7));
            bb := unsigned('0' & bv);
            ci := (others => '0');
            ci(0) := vcy;
            case f is
                when 0      => x9 := av + bb;      vcy := x9(8);
                when 1      => x9 := av + bb + ci; vcy := x9(8);
                when 2 | 7  => x9 := av - bb;      vcy := x9(8);   -- prestamo
                when 3      => x9 := av - bb - ci; vcy := x9(8);
                when 4      => x9 := av and bb;    vcy := '0';
                when 5      => x9 := av xor bb;    vcy := '0';
                when others => x9 := av or bb;     vcy := '0';
            end case;
            res := std_logic_vector(x9(7 downto 0));
            set_szp(res);
            if f /= 7 then
                r(7) := res;
            end if;
        end procedure;

        -- instrucciones de 4 estados, se ejecutan en T4
        procedure reg_exec (op : in byte_t) is
            variable d : natural range 0 to 7;
            variable s : natural range 0 to 7;
            variable c0 : std_logic;
        begin
            d  := to_integer(unsigned(op(5 downto 3)));
            s  := to_integer(unsigned(op(2 downto 0)));
            a  := r(7);
            c0 := vcy;
            if op(7 downto 6) = "01" then                         -- MOV r,r
                r(d) := r(s);
            elsif op(7 downto 6) = "10" then                      -- ALU r
                alu(d, r(s));
            elsif op(7 downto 6) = "00" and op(2 downto 0) = "100" then   -- INR r
                res := std_logic_vector(unsigned(r(d)) + 1); set_szp(res); r(d) := res;
            elsif op(7 downto 6) = "00" and op(2 downto 0) = "101" then   -- DCR r
                res := std_logic_vector(unsigned(r(d)) - 1); set_szp(res); r(d) := res;
            else
                case op is
                    when x"07" => vcy := a(7); r(7) := a(6 downto 0) & a(7);      -- RLC
                    when x"0F" => vcy := a(0); r(7) := a(0) & a(7 downto 1);      -- RRC
                    when x"17" => vcy := a(7); r(7) := a(6 downto 0) & c0;        -- RAL
                    when x"1F" => vcy := a(0); r(7) := c0 & a(7 downto 1);        -- RAR
                    when x"2F" => r(7) := not a;                                  -- CMA
                    when x"37" => vcy := '1';                                     -- STC
                    when x"3F" => vcy := not vcy;                                 -- CMC
                    when x"EB" =>                                                 -- XCHG
                        b := r(2); r(2) := r(4); r(4) := b;
                        b := r(3); r(3) := r(5); r(5) := b;
                    when others => null;                                          -- NOP
                end case;
            end if;
        end procedure;

        function cond (n : natural; s, z, p, cy : std_logic) return std_logic is
        begin
            case n is
                when 0      => return not z;    -- NZ
                when 1      => return z;        -- Z
                when 2      => return not cy;   -- NC
                when 3      => return cy;       -- C
                when 4      => return not p;    -- PO
                when 5      => return p;        -- PE
                when 6      => return not s;    -- P
                when others => return s;        -- M
            end case;
        end function;
    begin
        if rising_edge(clk) then
            we  <= '0';
            o3e <= '0';
            o4e <= '0';
            i2r <= '0';
            if clr = '1' then
                pc   <= unsigned(start_addr);
                mar  <= unsigned(start_addr);
                sp   <= (others => '0');
                t    <= 1;
                ir   <= (others => '0');
                rg   <= (others => (others => '0'));
                mdr  <= (others => '0');
                fs <= '0'; fz <= '0'; fp <= '0'; fcy <= '0';
                halt <= '0';
                take <= '1';
            elsif en = '1' and halt = '0' then
                -- copia del estado
                r := rg; vpc := pc; vsp := sp; vmar := mar; vmdr := mdr; vir := ir;
                vlo := lo; vhi := hi; vs := fs; vz := fz; vp := fp; vcy := fcy;
                vtake := take; vhalt := '0'; vt := t;
                vwe := '0'; vo3e := '0'; vo4e := '0'; vi2r := '0'; vo3 := o3; vo4 := o4d;
                fin := false;
                k   := TABLE(to_integer(unsigned(ir))).k;
                pp  := to_integer(unsigned(ir(5 downto 4)));
                cc  := to_integer(unsigned(ir(5 downto 3)));
                ss  := to_integer(unsigned(ir(2 downto 0)));
                addr := cat16(hi, lo);

                if vt = 1 then
                    vmar := vpc;
                elsif vt = 2 then
                    vpc := vpc + 1;
                elsif vt = 3 then
                    vir := mem_q;
                else
                    case k is
                        -- ------------------------------------------- 4 estados
                        when K_REG =>
                            reg_exec(ir); fin := true;

                        -- ------------------------------------------- INX DCX SPHL PCHL (6)
                        when K_X6 =>
                            if vt = 4 then
                                get_pair(2, w);
                                if ir = x"E9" then vpc := w;
                                elsif ir = x"F9" then vsp := w;
                                else
                                    get_pair(pp, w);
                                    if ir(3) = '0' then set_pair(pp, w + 1); else set_pair(pp, w - 1); end if;
                                end if;
                            elsif vt = 6 then fin := true;
                            end if;

                        -- ------------------------------------------- DAD (10)
                        when K_DAD =>
                            if vt = 4 then
                                get_pair(2, w); x17 := '0' & w;
                                get_pair(pp, w); x17 := x17 + ('0' & w);
                                vcy := x17(16);
                                set_pair(2, x17(15 downto 0));
                            elsif vt = 10 then fin := true;
                            end if;

                        -- ------------------------------------------- MOV r,M / ALU M (7)
                        when K_RDM =>
                            if vt = 4 then get_pair(2, vmar);
                            elsif vt = 6 then vmdr := mem_q;
                            elsif vt = 7 then
                                if ir(7) = '0' then r(cc) := mdr; else alu(cc, mdr); end if;
                                fin := true;
                            end if;

                        -- ------------------------------------------- MOV M,r (7)
                        when K_WRM =>
                            if vt = 4 then get_pair(2, vmar);
                            elsif vt = 5 then vmdr := r(ss);
                            elsif vt = 6 then vwe := '1';
                            elsif vt = 7 then fin := true;
                            end if;

                        -- ------------------------------------------- LDAX / STAX (7)
                        when K_LDAX =>
                            if vt = 4 then get_pair(pp, vmar);
                            elsif vt = 6 then vmdr := mem_q;
                            elsif vt = 7 then r(7) := mdr; fin := true;
                            end if;
                        when K_STAX =>
                            if vt = 4 then get_pair(pp, vmar);
                            elsif vt = 5 then vmdr := r(7);
                            elsif vt = 6 then vwe := '1';
                            elsif vt = 7 then fin := true;
                            end if;

                        -- ------------------------------------------- INR M / DCR M (10)
                        when K_INRM =>
                            if vt = 4 then get_pair(2, vmar);
                            elsif vt = 6 then vmdr := mem_q;
                            elsif vt = 7 then
                                if ir(0) = '0' then res := std_logic_vector(unsigned(mdr) + 1);
                                else res := std_logic_vector(unsigned(mdr) - 1); end if;
                                set_szp(res); vmdr := res;
                            elsif vt = 8 then vwe := '1';
                            elsif vt = 10 then fin := true;
                            end if;

                        -- ------------------------------------------- MVI r, ALU byte (7), MVI M (10), IN/OUT (10)
                        when K_IMM | K_MVIM | K_IO =>
                            if vt = 4 then vmar := vpc;
                            elsif vt = 5 then vpc := vpc + 1;
                            elsif vt = 6 then vmdr := mem_q;
                            elsif k = K_IMM then                               -- T7
                                if ir(7) = '0' then r(cc) := mdr; else alu(cc, mdr); end if;
                                fin := true;
                            elsif k = K_MVIM then
                                if vt = 7 then get_pair(2, vmar);
                                elsif vt = 8 then vwe := '1';
                                elsif vt = 10 then fin := true;
                                end if;
                            else                                               -- IN / OUT
                                if vt = 8 then
                                    if ir = x"DB" then
                                        if mdr = x"01" then
                                            r(7) := sw_in;
                                        elsif mdr = x"02" and in2_empty = '0' then
                                            r(7) := in2_data; vi2r := '1';    -- toma la tecla
                                        else
                                            r(7) := x"00";
                                        end if;
                                    else
                                        if mdr = x"03" then vo3 := r(7); vo3e := '1'; end if;
                                        if mdr = x"04" then vo4 := r(7); vo4e := '1'; end if;
                                    end if;
                                elsif vt = 10 then fin := true;
                                end if;
                            end if;

                        -- ------------------------------------------- HLT (5)
                        when K_HLT =>
                            if vt = 5 then vhalt := '1'; end if;

                        -- ------------------------------------------- RET (10)
                        when K_RET =>
                            if vt = 4 then vmar := vsp;
                            elsif vt = 6 then vlo := mem_q;
                            elsif vt = 7 then vmar := vsp + 1;
                            elsif vt = 9 then vhi := mem_q;
                            elsif vt = 10 then
                                vpc := cat16(hi, lo); vsp := vsp + 2; fin := true;
                            end if;

                        -- ------------------------------------------- Rcc (12/6)
                        when K_RCC =>
                            if vt = 4 then
                                vtake := cond(cc, fs, fz, fp, fcy);
                            elsif take = '0' then
                                if vt = 6 then fin := true; end if;
                            elsif vt = 5 then vmar := vsp;
                            elsif vt = 7 then vlo := mem_q;
                            elsif vt = 8 then vmar := vsp + 1;
                            elsif vt = 10 then vhi := mem_q;
                            elsif vt = 11 then vpc := cat16(hi, lo); vsp := vsp + 2;
                            elsif vt = 12 then fin := true;
                            end if;

                        -- ------------------------------------------- PUSH (12)
                        when K_PUSH =>
                            if vt = 4 then vmar := vsp - 1;
                            elsif vt = 5 then
                                if pp = 3 then vmdr := r(7); else vmdr := r(2 * pp); end if;
                            elsif vt = 6 then vwe := '1';
                            elsif vt = 7 then vmar := vsp - 2;
                            elsif vt = 8 then
                                if pp = 3 then vmdr := fs & fz & "000" & fp & '0' & fcy;
                                else vmdr := r(2 * pp + 1); end if;
                            elsif vt = 9 then vwe := '1';
                            elsif vt = 10 then vsp := vsp - 2;
                            elsif vt = 12 then fin := true;
                            end if;

                        -- ------------------------------------------- POP (10), XTHL (16)
                        when K_POP | K_XTHL =>
                            if vt = 4 then vmar := vsp;
                            elsif vt = 6 then vlo := mem_q;
                            elsif vt = 7 then vmar := vsp + 1;
                            elsif vt = 9 then vhi := mem_q;
                            elsif k = K_POP then
                                if vt = 10 then
                                if pp = 3 then
                                    r(7) := hi;
                                    vs := lo(7); vz := lo(6); vp := lo(2); vcy := lo(0);
                                else
                                    r(2 * pp) := hi; r(2 * pp + 1) := lo;
                                end if;
                                vsp := vsp + 2; fin := true;
                                end if;
                            else                                               -- XTHL
                                if vt = 10 then vmar := vsp;
                                elsif vt = 11 then vmdr := r(5);
                                elsif vt = 12 then vwe := '1';
                                elsif vt = 13 then vmar := vsp + 1;
                                elsif vt = 14 then vmdr := r(4);
                                elsif vt = 15 then vwe := '1';
                                elsif vt = 16 then r(5) := lo; r(4) := hi; fin := true;
                                end if;
                            end if;

                        -- ------------------------------------------- JMP/Jcc, LXI, LDA, STA, LHLD, SHLD, CALL/Ccc
                        when others =>
                            if vt = 4 then
                                cnd := '1';
                                if (k = K_JMP and ir /= x"C3") or (k = K_CALL and ir /= x"CD") then
                                    cnd := cond(cc, fs, fz, fp, fcy);
                                end if;
                                vtake := cnd;
                                if cnd = '1' then vmar := vpc; else vpc := vpc + 1; end if;
                            elsif take = '0' then                              -- no se cumple
                                if vt = 5 then vpc := vpc + 1;
                                elsif (k = K_JMP and vt = 7) or (k = K_CALL and vt = 9) then fin := true;
                                end if;
                            elsif vt = 5 then vpc := vpc + 1;
                            elsif vt = 6 then vlo := mem_q;
                            elsif vt = 7 then vmar := vpc;
                            elsif vt = 8 then vpc := vpc + 1;
                            elsif vt = 9 then vhi := mem_q;
                            elsif k = K_JMP then                               -- T10
                                vpc := addr; fin := true;
                            elsif k = K_LXI then                               -- T10
                                set_pair(pp, addr); fin := true;
                            elsif k = K_LDA then
                                if vt = 10 then vmar := addr;
                                elsif vt = 12 then vmdr := mem_q;
                                elsif vt = 13 then r(7) := mdr; fin := true;
                                end if;
                            elsif k = K_STA then
                                if vt = 10 then vmar := addr;
                                elsif vt = 11 then vmdr := r(7);
                                elsif vt = 12 then vwe := '1';
                                elsif vt = 13 then fin := true;
                                end if;
                            elsif k = K_LHLD then
                                if vt = 10 then vmar := addr;
                                elsif vt = 12 then r(5) := mem_q;
                                elsif vt = 13 then vmar := addr + 1;
                                elsif vt = 15 then r(4) := mem_q;
                                elsif vt = 16 then fin := true;
                                end if;
                            elsif k = K_SHLD then
                                if vt = 10 then vmar := addr;
                                elsif vt = 11 then vmdr := r(5);
                                elsif vt = 12 then vwe := '1';
                                elsif vt = 13 then vmar := addr + 1;
                                elsif vt = 14 then vmdr := r(4);
                                elsif vt = 15 then vwe := '1';
                                elsif vt = 16 then fin := true;
                                end if;
                            else                                               -- CALL / Ccc
                                if vt = 10 then vmar := vsp - 1;
                                elsif vt = 11 then vmdr := std_logic_vector(vpc(15 downto 8));
                                elsif vt = 12 then vwe := '1';
                                elsif vt = 13 then vmar := vsp - 2;
                                elsif vt = 14 then vmdr := std_logic_vector(vpc(7 downto 0));
                                elsif vt = 15 then vwe := '1';
                                elsif vt = 16 then vsp := vsp - 2; vpc := addr;
                                elsif vt = 18 then fin := true;
                                end if;
                            end if;
                    end case;
                end if;

                -- siguiente estado
                if vhalt = '1' then
                    null;                                   -- se queda en T5
                elsif fin then
                    vt := 1;
                elsif vt < 18 then
                    vt := vt + 1;
                end if;

                -- copia de regreso
                rg <= r; pc <= vpc; sp <= vsp; mar <= vmar; mdr <= vmdr; ir <= vir;
                lo <= vlo; hi <= vhi; fs <= vs; fz <= vz; fp <= vp; fcy <= vcy;
                take <= vtake; halt <= vhalt; t <= vt;
                we <= vwe; o3 <= vo3; o3e <= vo3e; o4d <= vo4; o4e <= vo4e; i2r <= vi2r;
            end if;
        end if;
    end process;

    mem_addr  <= std_logic_vector(mar);
    mem_we    <= we;
    mem_din   <= mdr;
    pc_o      <= std_logic_vector(pc);
    sp_o      <= std_logic_vector(sp);
    t_o       <= std_logic_vector(to_unsigned(t, 5));
    ir_o      <= ir;
    a_o       <= rg(7);
    b_o       <= rg(0);
    c_o       <= rg(1);
    d_o       <= rg(2);
    e_o       <= rg(3);
    h_o       <= rg(4);
    l_o       <= rg(5);
    f_o       <= fs & fz & "000" & fp & '0' & fcy;
    halted    <= halt;
    in2_rd    <= i2r;
    out3      <= o3;
    out3_ev   <= o3e;
    out4_ev   <= o4e;
    out4_data <= o4d;
end architecture;
