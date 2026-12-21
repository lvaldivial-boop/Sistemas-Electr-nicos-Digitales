-- ============================================================================
-- SAP-2 : CPU (Malvino & Brown, cap. 11)
--   Registros: PC (16), MAR (16), MDR (8), IR (8), A, TMP, B, C (8)
--   Banderas: S (signo) y Z (cero), afectadas por ADD, SUB, ANA, ORA, XRA,
--             ANI, ORI, XRI, INR y DCR.
--   Puertos: IN 01 = interruptores, IN 02 = 00H (reservado),
--            OUT 03 = LEDs / displays, OUT 04 = caracter a la terminal (PuTTY)
--   CALL guarda la direccion de regreso en FFFEH (byte bajo) y FFFFH (alto).
--
--   Cada pulso en_r es un estado T. Busqueda: T1 MAR<-PC, T2 PC<-PC+1,
--   T3 IR<-M. Ejecucion a partir de T4, con los estados T del libro:
--     4: ADD SUB ANA ORA XRA INR DCR MOV CMA RAL RAR NOP
--     5: HLT    7: MVI ANI ORI XRI, JZ/JNZ/JM sin salto
--    10: JMP, JZ/JNZ/JM con salto, RET, IN, OUT    13: LDA STA    18: CALL
--   (Equivale estado por estado al modelo de referencia sap2ref.py)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sap2_cpu is
    port (
        clk        : in  std_logic;
        clr        : in  std_logic;
        en         : in  std_logic;                      -- un estado T
        start_addr : in  std_logic_vector(15 downto 0);  -- PC despues de CLR
        sw_in      : in  std_logic_vector(7 downto 0);   -- puerto de entrada 1
        -- memoria (puerto A)
        mem_addr   : out std_logic_vector(15 downto 0);
        mem_q      : in  std_logic_vector(7 downto 0);
        mem_we     : out std_logic;
        mem_din    : out std_logic_vector(7 downto 0);
        -- estado visible
        pc_o       : out std_logic_vector(15 downto 0);
        t_o        : out std_logic_vector(4 downto 0);
        ir_o       : out std_logic_vector(7 downto 0);
        a_o        : out std_logic_vector(7 downto 0);
        b_o        : out std_logic_vector(7 downto 0);
        c_o        : out std_logic_vector(7 downto 0);
        s_o        : out std_logic;
        z_o        : out std_logic;
        halted     : out std_logic;
        -- puertos de salida
        out3       : out std_logic_vector(7 downto 0);
        out3_ev    : out std_logic;                       -- pulso al ejecutar OUT 03
        out4_ev    : out std_logic;                       -- pulso al ejecutar OUT 04
        out4_data  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of sap2_cpu is
    -- clases de instruccion
    constant K_SIMPLE : natural := 0;   -- 4 estados
    constant K_IMM    : natural := 1;   -- MVI, ANI, ORI, XRI
    constant K_JUMP   : natural := 2;   -- JMP, JZ, JNZ, JM
    constant K_LDA    : natural := 3;
    constant K_STA    : natural := 4;
    constant K_CALL   : natural := 5;
    constant K_RET    : natural := 6;
    constant K_IO     : natural := 7;   -- IN, OUT
    constant K_HLT    : natural := 8;

    function klass (op : std_logic_vector(7 downto 0)) return natural is
    begin
        case op is
            when x"3E" | x"06" | x"0E" | x"E6" | x"F6" | x"EE" => return K_IMM;
            when x"C3" | x"CA" | x"C2" | x"FA"               => return K_JUMP;
            when x"3A" => return K_LDA;
            when x"32" => return K_STA;
            when x"CD" => return K_CALL;
            when x"C9" => return K_RET;
            when x"DB" | x"D3" => return K_IO;
            when x"76" => return K_HLT;
            when others => return K_SIMPLE;   -- incluye NOP y codigos no definidos
        end case;
    end function;

    signal pc, mar     : unsigned(15 downto 0) := x"0800";
    signal mdr, ir     : std_logic_vector(7 downto 0) := (others => '0');
    signal a, b, c     : std_logic_vector(7 downto 0) := (others => '0');
    signal tmp_lo, tmp_hi : std_logic_vector(7 downto 0) := (others => '0');
    signal s, z        : std_logic := '0';
    signal t           : natural range 1 to 18 := 1;
    signal halt        : std_logic := '0';
    signal take        : std_logic := '1';
    signal we          : std_logic := '0';
    signal o3          : std_logic_vector(7 downto 0) := (others => '0');
    signal o3e, o4e    : std_logic := '0';
    signal o4d         : std_logic_vector(7 downto 0) := (others => '0');
begin
    process (clk)
        variable k      : natural;
        variable fin    : boolean;
        variable src, r : std_logic_vector(7 downto 0);
        variable res    : unsigned(7 downto 0);
        variable sel    : std_logic_vector(2 downto 0);
        variable wr_flags : boolean;
    begin
        if rising_edge(clk) then
            we  <= '0';
            o3e <= '0';
            o4e <= '0';
            if clr = '1' then
                pc   <= unsigned(start_addr);
                mar  <= unsigned(start_addr);
                t    <= 1;
                ir   <= (others => '0');
                a    <= (others => '0');
                b    <= (others => '0');
                c    <= (others => '0');
                mdr  <= (others => '0');
                s    <= '0';
                z    <= '0';
                halt <= '0';
                take <= '1';
            elsif en = '1' and halt = '0' then
                fin := false;
                k   := klass(ir);
                wr_flags := false;
                res := (others => '0');

                if t = 1 then
                    mar <= pc;
                elsif t = 2 then
                    pc <= pc + 1;
                elsif t = 3 then
                    ir <= mem_q;
                else
                    case k is
                        -- ------------------------------------------- 4 estados
                        when K_SIMPLE =>
                            -- registro fuente (bits 2..0): 111 A, 000 B, 001 C
                            sel := ir(2 downto 0);
                            if sel = "000" then src := b;
                            elsif sel = "001" then src := c;
                            else src := a; end if;
                            -- registro destino de INR/DCR/MOV (bits 5..3)
                            sel := ir(5 downto 3);
                            if sel = "000" then r := b;
                            elsif sel = "001" then r := c;
                            else r := a; end if;

                            case ir is
                                when x"80" | x"81" =>                         -- ADD
                                    res := unsigned(a) + unsigned(src); a <= std_logic_vector(res); wr_flags := true;
                                when x"90" | x"91" =>                         -- SUB
                                    res := unsigned(a) - unsigned(src); a <= std_logic_vector(res); wr_flags := true;
                                when x"A0" | x"A1" =>                         -- ANA
                                    res := unsigned(a and src); a <= std_logic_vector(res); wr_flags := true;
                                when x"B0" | x"B1" =>                         -- ORA
                                    res := unsigned(a or src); a <= std_logic_vector(res); wr_flags := true;
                                when x"A8" | x"A9" =>                         -- XRA
                                    res := unsigned(a xor src); a <= std_logic_vector(res); wr_flags := true;
                                when x"3C" | x"04" | x"0C" =>                 -- INR
                                    res := unsigned(r) + 1; wr_flags := true;
                                when x"3D" | x"05" | x"0D" =>                 -- DCR
                                    res := unsigned(r) - 1; wr_flags := true;
                                when x"78" | x"79" | x"47" | x"41" | x"4F" | x"48" =>   -- MOV
                                    res := unsigned(src);
                                when x"2F" =>                                 -- CMA
                                    a <= not a;
                                when x"17" =>                                 -- RAL
                                    a <= a(6 downto 0) & a(7);
                                when x"1F" =>                                 -- RAR
                                    a <= a(0) & a(7 downto 1);
                                when others => null;                          -- NOP
                            end case;
                            -- escritura del destino para INR, DCR y MOV
                            case ir is
                                when x"3C" | x"04" | x"0C" | x"3D" | x"05" | x"0D" |
                                     x"78" | x"79" | x"47" | x"41" | x"4F" | x"48" =>
                                    if sel = "000" then b <= std_logic_vector(res);
                                    elsif sel = "001" then c <= std_logic_vector(res);
                                    else a <= std_logic_vector(res); end if;
                                when others => null;
                            end case;
                            fin := true;

                        -- ------------------------------------------- MVI / ANI / ORI / XRI
                        when K_IMM =>
                            if t = 4 then mar <= pc;
                            elsif t = 5 then pc <= pc + 1;
                            elsif t = 6 then mdr <= mem_q;
                            else                                              -- T7
                                case ir is
                                    when x"3E" => a <= mdr;
                                    when x"06" => b <= mdr;
                                    when x"0E" => c <= mdr;
                                    when x"E6" => res := unsigned(a and mdr); a <= std_logic_vector(res); wr_flags := true;
                                    when x"F6" => res := unsigned(a or mdr);  a <= std_logic_vector(res); wr_flags := true;
                                    when others => res := unsigned(a xor mdr); a <= std_logic_vector(res); wr_flags := true;
                                end case;
                                fin := true;
                            end if;

                        -- ------------------------------------------- RET (10)
                        when K_RET =>
                            if t = 4 then mar <= x"FFFE";
                            elsif t = 6 then tmp_lo <= mem_q;
                            elsif t = 7 then mar <= x"FFFF";
                            elsif t = 9 then tmp_hi <= mem_q;
                            elsif t = 10 then pc <= unsigned(tmp_hi & tmp_lo); fin := true;
                            end if;

                        -- ------------------------------------------- IN / OUT (10)
                        when K_IO =>
                            if t = 4 then mar <= pc;
                            elsif t = 5 then pc <= pc + 1;
                            elsif t = 6 then mdr <= mem_q;
                            elsif t = 8 then
                                if ir = x"DB" then                            -- IN
                                    if mdr = x"01" then a <= sw_in; else a <= x"00"; end if;
                                else                                          -- OUT
                                    if mdr = x"03" then o3 <= a; o3e <= '1'; end if;
                                    if mdr = x"04" then o4d <= a; o4e <= '1'; end if;
                                end if;
                            elsif t = 10 then fin := true;
                            end if;

                        -- ------------------------------------------- HLT (5)
                        when K_HLT =>
                            if t = 5 then halt <= '1'; end if;

                        -- ------------------------------------------- JMP, Jcc, LDA, STA, CALL
                        when others =>
                            if t = 4 then
                                -- decide el salto condicional
                                if (ir = x"CA" and z = '0') or (ir = x"C2" and z = '1') or
                                   (ir = x"FA" and s = '0') then
                                    take <= '0';
                                    pc   <= pc + 1;                           -- salta el byte bajo
                                else
                                    take <= '1';
                                    mar  <= pc;
                                end if;
                            elsif take = '0' then                             -- no tomado: 7 estados
                                if t = 5 then pc <= pc + 1;
                                elsif t = 7 then fin := true;
                                end if;
                            elsif t = 5 then pc <= pc + 1;
                            elsif t = 6 then tmp_lo <= mem_q;
                            elsif t = 7 then mar <= pc;
                            elsif t = 8 then pc <= pc + 1;
                            elsif t = 9 then tmp_hi <= mem_q;
                            elsif k = K_JUMP then                             -- T10
                                pc <= unsigned(tmp_hi & tmp_lo); fin := true;
                            elsif k = K_LDA then
                                if t = 10 then mar <= unsigned(tmp_hi & tmp_lo);
                                elsif t = 12 then mdr <= mem_q;
                                elsif t = 13 then a <= mdr; fin := true;
                                end if;
                            elsif k = K_STA then
                                if t = 10 then mar <= unsigned(tmp_hi & tmp_lo);
                                elsif t = 11 then mdr <= a;
                                elsif t = 12 then we <= '1';                  -- M[MAR] <- MDR
                                elsif t = 13 then fin := true;
                                end if;
                            else                                              -- CALL (18)
                                if t = 10 then mar <= x"FFFE";
                                elsif t = 11 then mdr <= std_logic_vector(pc(7 downto 0));
                                elsif t = 12 then we <= '1';
                                elsif t = 13 then mar <= x"FFFF";
                                elsif t = 14 then mdr <= std_logic_vector(pc(15 downto 8));
                                elsif t = 15 then we <= '1';
                                elsif t = 16 then pc <= unsigned(tmp_hi & tmp_lo);
                                elsif t = 18 then fin := true;
                                end if;
                            end if;
                    end case;
                end if;

                if wr_flags then
                    s <= res(7);
                    if res = 0 then z <= '1'; else z <= '0'; end if;
                end if;

                if fin then
                    t <= 1;
                elsif not (k = K_HLT and t = 5 and t > 3) then
                    t <= t + 1;
                end if;
            end if;
        end if;
    end process;

    mem_addr  <= std_logic_vector(mar);
    mem_we    <= we;
    mem_din   <= mdr;
    pc_o      <= std_logic_vector(pc);
    t_o       <= std_logic_vector(to_unsigned(t, 5));
    ir_o      <= ir;
    a_o       <= a;
    b_o       <= b;
    c_o       <= c;
    s_o       <= s;
    z_o       <= z;
    halted    <= halt;
    out3      <= o3;
    out3_ev   <= o3e;
    out4_ev   <= o4e;
    out4_data <= o4d;
end architecture;
