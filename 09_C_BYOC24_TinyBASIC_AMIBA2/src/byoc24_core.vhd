-- =====================================================================
-- BYOC-24 CPU (R. Whipple) - version portable en VHDL para Xilinx ISE
--
-- Traduccion del esquematico BYOC_24.bdf (Quartus 18.1, Cyclone V) a VHDL
-- generico: sin megafunciones LPM/altsyncram y sin relojes compuertos.
--
-- El original genera dos relojes compuertos a partir de CLOCK:
--   Clk0 (busqueda: PROM, DROM, lectura de RAM, IRAM, SP, CR)
--   Clk1 (ejecucion: registros A..L, PC, IROM, carry, Z, escritura de RAM)
-- Aqui todo corre con un solo reloj (CLOCK) y "clock enables":
--   E0  : se lee la instruccion de la PROM
--   E0B : todo lo demas de Clk0 (ya ve la instruccion nueva, como en el
--         hardware real: la RAM, IRAM y las pilas usan la instruccion actual)
--   E1  : todo lo de Clk1
--   E2  : sin uso con ZMODE=1
-- Cada instruccion dura 4 ciclos de CLOCK (12.5 MHz con un cristal de 50 MHz).
--
-- Comportamiento verificado en simulacion corriendo el Tiny BASIC original
-- (aritmetica, PRINT, INPUT, GOSUB, RPT, DIM, POKE/PEEK, LIST, LOAD 0..6).
-- Dos detalles que el esquematico no deja claros y que se fijaron asi:
--   * ZMODE=1  : la bandera Z se captura junto con el carry (en E1).
--   * RDW_NEW  : si un CALL va seguido de RET, la pila de retorno entrega
--                la direccion recien escrita.
--
-- Las ecuaciones de control (seccion "logica de control") se copiaron
-- tal cual del VHDL exportado por Quartus; solo se renombraron:
--   PROM_ALTERA_SYNTHESIZED -> PROM,  SYNTHESIZED_WIRE_n -> wn,
--   OUT -> OUTI, RETURN -> RETN (palabras reservadas de VHDL).
-- =====================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.byoc_rom_pkg.all;

entity byoc24_core is
  generic (
    CLKS_PER_BIT : integer := 434;   -- 50 MHz / 115200 baudios
    RAM_FULL     : boolean := false; -- true = 64 KB como el original (no cabe en el Spartan 6 LX9/LX16 junto con las ROM)
    RAM_ABITS    : integer := 15;    -- si RAM_FULL=false: 2**RAM_ABITS bytes ($0000-$7FFF) + pagina $FF00-$FFFF
    RDW_NEW      : boolean := true;  -- pila de retorno: CALL seguido de RET lee el dato nuevo
    ZMODE        : integer := 1      -- 1: Z en E1 (correcto), 0: Z en E2
  );
  port (
    CLOCK   : in  std_logic;         -- 50 MHz
    RESET   : in  std_logic;         -- '0' = reset (igual que el original)
    RUN     : in  std_logic;         -- '1' = correr
    SerIn   : in  std_logic;
    SerOut  : out std_logic;
    -- senales de depuracion (mismas que el original)
    Clk0    : out std_logic;
    Clk1    : out std_logic;
    IOR     : out std_logic;
    IOW     : out std_logic;
    txbusy  : out std_logic;
    ADRS    : out std_logic_vector(15 downto 0);
    AReg32  : out std_logic_vector(7 downto 0);
    HReg    : out std_logic_vector(7 downto 0);
    LReg    : out std_logic_vector(7 downto 0);
    ioinp   : out std_logic_vector(7 downto 0);
    IOOut   : out std_logic_vector(7 downto 0);
    IOPort  : out std_logic_vector(7 downto 0);
    PROMout : out std_logic_vector(23 downto 0)
  );
end entity;

architecture rtl of byoc24_core is
  -- ---------------- secuenciador de fases ----------------
  signal rst_meta, rst_sync : std_logic := '1';
  signal Rst      : std_logic;
  signal run_q    : std_logic := '0';
  signal phase    : unsigned(1 downto 0) := "00";
  signal E0, E0B, E1, E2 : std_logic;

  -- ---------------- constantes ----------------
  constant zerox1  : std_logic := '0';
  constant onex1   : std_logic := '1';
  constant zerox8  : std_logic_vector(7 downto 0)  := x"00";
  constant onex8   : std_logic_vector(7 downto 0)  := x"01";
  constant two55x8 : std_logic_vector(7 downto 0)  := x"FF";
  constant zeroX16 : std_logic_vector(15 downto 0) := x"0000";
  constant onex16  : std_logic_vector(15 downto 0) := x"0001";
  constant ffffx16 : std_logic_vector(15 downto 0) := x"FFFF";

  -- ---------------- registros ----------------
  signal PROM   : std_logic_vector(23 downto 0) := (others => '0');
  signal DROM   : std_logic_vector(7 downto 0)  := (others => '0');
  signal ADRSr  : std_logic_vector(15 downto 0) := (others => '0');
  signal IRAM, IROM : std_logic_vector(15 downto 0) := (others => '0');
  signal AReg, BReg, CReg, DReg, EReg, HR, LR : std_logic_vector(7 downto 0) := (others => '0');
  signal MReg, PV : std_logic_vector(7 downto 0) := (others => '0');
  signal RAD    : std_logic_vector(15 downto 0) := (others => '0');
  signal CS, zs : std_logic := '0';
  signal w128   : std_logic_vector(7 downto 0) := (others => '0');  -- SP pila de datos
  signal w129   : std_logic_vector(7 downto 0) := (others => '0');  -- CR pila de retorno

  -- ---------------- buses combinacionales ----------------
  signal HL, MADRS : std_logic_vector(15 downto 0);
  signal op0, op1, ALUR, ALURX, DestReg, SrceReg : std_logic_vector(7 downto 0);
  signal C0, C1, C2, C3, CIREG, ZIREG : std_logic;
  signal MWEN, w23, w24, w25, w30, w31, w32, w33 : std_logic;
  signal w0, w1, w2, w3, w6, w7, w10, w11, w18, w20, w22 : std_logic_vector(15 downto 0);
  signal w5, w9, w29, w34, w95, w96, w97, w98 : std_logic_vector(7 downto 0);
  signal w107, w108, w109, w110, w111, w112, w113, w114, w115, w116 : std_logic_vector(7 downto 0);
  signal w117, w119, w120 : std_logic_vector(7 downto 0);
  signal w27, w36, w99, w103, w104, w105, w106 : std_logic;
  signal ioinp_s : std_logic_vector(7 downto 0);
  signal sel_w0, sel_w1, sel_w2, sel_w5, sel_w9, sel_ma : std_logic_vector(1 downto 0);
  signal rcvavail, txbusy_s, tx_dv, tx_done, rx_dv : std_logic := '0';
  signal tx_start, rcv_clear : std_logic;

  -- ---------------- memorias ----------------
  type ram_t   is array (natural range <>) of std_logic_vector(7 downto 0);
  type ram16_t is array (0 to 255) of std_logic_vector(15 downto 0);
  signal ram_we : std_logic;
  signal rampg : ram_t(0 to 255) := (others => (others => '0'));  -- pagina $FFxx
  signal rampp : ram_t(0 to 255) := (others => (others => '0'));  -- pila PUSH/POP
  signal ram0  : ram16_t := (others => (others => '0'));          -- pila de CALL/RET
  signal rom_p : PROM_INIT_T := PROM_INIT;
  -- El BASIC copia DROM[$17..$18] a $FF17/$FF18 = fin de memoria ($FEFF).
  -- Con RAM reducida se cambia a la ultima direccion real, asi el BASIC
  -- marca "memoria llena" en vez de escribir fuera de la RAM.
  function drom_patched return DROM_INIT_T is
    variable r : DROM_INIT_T := DROM_INIT;
  begin
    if not RAM_FULL then
      r(16#17#) := x"FF";
      r(16#18#) := std_logic_vector(to_unsigned(2**(RAM_ABITS-8) - 1, 8));
    end if;
    return r;
  end function;
  signal rom_d : DROM_INIT_T := drom_patched;
  -- Las ROM y la RAM principal (ram_sdp.vhd) van en Block RAM (21 de 32 bloques);
  -- las tres memorias pequenas de 256 posiciones van en LUTs.
  attribute rom_style : string;
  attribute ram_style : string;
  attribute rom_style of rom_p : signal is "block";
  attribute rom_style of rom_d : signal is "block";
  attribute ram_style of rampp : signal is "distributed";
  attribute ram_style of ram0  : signal is "distributed";
  attribute ram_style of rampg : signal is "distributed";
  signal ram_sel_pg : std_logic := '0';
  signal mreg_main, mreg_pg : std_logic_vector(7 downto 0) := (others => '0');
  signal rnd_div : unsigned(6 downto 0) := (others => '0');
  signal rnd_cnt : unsigned(7 downto 0) := (others => '0');

  -- senales de la logica de control copiada del original
  signal CALL : std_logic;
  signal CPIINDX : std_logic;
  signal CPIINDXN : std_logic;
  signal CRTF : std_logic;
  signal HLorPROM : std_logic;
  signal IDX : std_logic;
  signal INP : std_logic;
  signal JCS : std_logic;
  signal JMP : std_logic;
  signal JUMP : std_logic;
  signal JZS : std_logic;
  signal LS : std_logic;
  signal OUTI : std_logic;
  signal POP : std_logic;
  signal PUSH : std_logic;
  signal RET : std_logic;
  signal RETN : std_logic;
  signal RRO : std_logic;
  signal RRSP : std_logic;
  signal S1O3 : std_logic;
  signal STC : std_logic;
  signal us : std_logic;
  signal w100 : std_logic;
  signal w101 : std_logic;
  signal w102 : std_logic;
  signal w118 : std_logic;
  signal w12 : std_logic;
  signal w121 : std_logic;
  signal w126 : std_logic;
  signal w131 : std_logic;
  signal w132 : std_logic;
  signal w133 : std_logic;
  signal w134 : std_logic;
  signal w135 : std_logic;
  signal w19 : std_logic;
  signal w21 : std_logic;
  signal w28 : std_logic;
  signal w40 : std_logic;
  signal w43 : std_logic;
  signal w44 : std_logic;
  signal w45 : std_logic;
  signal w46 : std_logic;
  signal w47 : std_logic;
  signal w50 : std_logic;
  signal w51 : std_logic;
  signal w52 : std_logic;
  signal w53 : std_logic;
  signal w54 : std_logic;
  signal w55 : std_logic;
  signal w56 : std_logic;
  signal w57 : std_logic;
  signal w58 : std_logic;
  signal w59 : std_logic;
  signal w60 : std_logic;
  signal w61 : std_logic;
  signal w64 : std_logic;
  signal w65 : std_logic;
  signal w66 : std_logic;
  signal w67 : std_logic;
  signal w68 : std_logic;
  signal w69 : std_logic;
  signal w70 : std_logic;
  signal w71 : std_logic;
  signal w72 : std_logic;
  signal w73 : std_logic;
  signal w74 : std_logic;
  signal w75 : std_logic;
  signal w76 : std_logic;
  signal w79 : std_logic;
  signal w80 : std_logic;
  signal w81 : std_logic;
  signal w82 : std_logic;
  signal w84 : std_logic;
  signal w86 : std_logic;
  signal w88 : std_logic;
  signal w89 : std_logic;
  signal w90 : std_logic;
  signal w91 : std_logic;
  signal w92 : std_logic;
  signal w93 : std_logic;
  signal w94 : std_logic;
begin
  -- =================================================================
  -- Reset y secuenciador de fases (sustituye a ff0..ff4 y a los relojes
  -- compuertos Clk0/Clk1 del esquematico)
  -- =================================================================
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      rst_meta <= not RESET;
      rst_sync <= rst_meta;
    end if;
  end process;
  Rst <= rst_sync;

  process (CLOCK) begin
    if rising_edge(CLOCK) then
      run_q <= Rst or RUN;                 -- ff0 del original
      if Rst = '1' then
        phase <= "00";
      elsif run_q = '1' then
        phase <= phase + 1;
      end if;
    end if;
  end process;
  E0  <= '1' when run_q = '1' and phase = "00" else '0';
  E0B <= '1' when run_q = '1' and phase = "01" else '0';
  E1 <= '1' when run_q = '1' and phase = "10" else '0';
  E2 <= '1' when run_q = '1' and phase = "11" else '0';

  -- =================================================================
  -- Logica de control (copiada del VHDL exportado por Quartus)
  -- =================================================================
  w134 <= NOT(PROM(9));
  OUTI <= PROM(21) AND PROM(23) AND w40 AND PROM(8) AND w132 AND w132;
  w40 <= NOT(PROM(22));
  w132 <= NOT(PROM(9));
  POP <= PROM(21) AND PROM(23) AND w43 AND w44 AND PROM(9) AND PROM(9);
  w43 <= NOT(PROM(22));
  w44 <= NOT(PROM(8));
  PUSH <= PROM(21) AND PROM(23) AND w45 AND PROM(8) AND PROM(9) AND PROM(9);
  w45 <= NOT(PROM(22));
  CALL <= PROM(23) AND PROM(22) AND w46 AND w47;
  w47 <= NOT(PROM(20));
  w46 <= NOT(PROM(21));
  LS <= w50 AND PROM(22) AND w51;
  w50 <= NOT(PROM(23));
  w51 <= NOT(PROM(21));
  RRO <= PROM(23) AND w52 AND w53;
  w53 <= NOT(PROM(21));
  w52 <= NOT(PROM(22));
  w57 <= PROM(23) AND PROM(22) AND PROM(21) AND PROM(20);
  w59 <= PROM(21) AND PROM(23) AND PROM(22) AND JZS AND w54 AND w55;
  w54 <= NOT(PROM(20));
  w55 <= NOT(PROM(19));
  w58 <= PROM(21) AND PROM(23) AND PROM(22) AND JCS AND w56 AND PROM(19);
  w56 <= NOT(PROM(20));
  JUMP <= w57 OR CALL OR w58 OR w59;
  IDX <= w60 AND PROM(22) AND PROM(21);
  w60 <= NOT(PROM(23));
  w69 <= w61 AND PROM(23) AND PROM(22) AND PROM(20) AND w133 AND w133;
  w61 <= NOT(PROM(21));
  w133 <= NOT(PROM(19));
  w67 <= PROM(23) AND w64 AND PROM(22) AND PROM(20) AND JZS AND w65 AND JZS AND PROM(19);
  w64 <= NOT(PROM(21));
  w65 <= NOT(PROM(17));
  w68 <= PROM(23) AND w66 AND PROM(22) AND PROM(20) AND JCS AND PROM(17) AND JCS AND PROM(19);
  w66 <= NOT(PROM(21));
  RETN <= w67 OR w68 OR w69;
  CRTF <= RET OR CALL;
  STC <= PROM(13) AND w70 AND PROM(12) AND PROM(14) AND RRO AND RRO;
  w70 <= NOT(PROM(11));
  RET <= PROM(23) AND PROM(22) AND w71 AND PROM(20);
  S1O3 <= PROM(10) OR PROM(8);
  w121 <= RRO AND PROM(8);
  w12 <= NOT(JMP OR PUSH OR IDX OR OUTI OR STC OR CRTF);
  HLorPROM <= PROM(19) AND w72;
  w72 <= NOT(PROM(16));
  JMP <= PROM(21) AND PROM(22) AND PROM(23);
  RRSP <= RRO AND PROM(9);
  w21 <= IDX AND PROM(18) AND CPIINDXN;
  w71 <= NOT(PROM(21));
  CPIINDXN <= NOT(PROM(21) AND PROM(22) AND w73 AND PROM(16) AND PROM(19) AND PROM(16));
  w73 <= NOT(PROM(23));
  w19 <= IDX AND w74 AND CPIINDXN;
  w100 <= NOT(ALUR(7) OR ALUR(5) OR ALUR(6) OR ALUR(4) OR ALUR(2) OR ALUR(3) OR ALUR(1) OR ALUR(0));
  w131 <= CPIINDX OR RRO;
  JZS <= PROM(18) XOR zs;
  INP <= PROM(21) AND PROM(23) AND w75 AND w76 AND w134 AND w134;
  JCS <= PROM(18) XOR CS;
  CPIINDX <= NOT(CPIINDXN);
  w74 <= NOT(PROM(18));
  w28 <= RETN OR CALL;
  w102 <= NOT(C1);
  w101 <= NOT(C3);
  us <= w79 AND w80 AND w81 AND w82 AND w135 AND w84 AND w135 AND w86;
  w75 <= NOT(PROM(22));
  w135 <= NOT(PROM(7));
  w84 <= NOT(PROM(6));
  w86 <= NOT(PROM(5));
  w82 <= NOT(PROM(4));
  w80 <= NOT(PROM(3));
  w79 <= NOT(PROM(1));
  w81 <= NOT(PROM(2));
  w93 <= NOT(PROM(7));
  w91 <= NOT(PROM(6));
  w92 <= NOT(PROM(5));
  w76 <= NOT(PROM(8));
  w94 <= NOT(PROM(4));
  w90 <= NOT(PROM(3));
  w89 <= NOT(PROM(2));
  w88 <= NOT(PROM(0));
  w118 <= w88 AND w89 AND PROM(1) AND w90 AND w91 AND w92 AND w93 AND w94;
  w126 <= NOT(CS);

  -- =================================================================
  -- Decodificador de destino (ded0, dec8x1e)
  -- =================================================================
  MWEN <= w12 when PROM(20 downto 18) = "000" else '0';
  w33  <= w12 when PROM(20 downto 18) = "001" else '0';   -- L
  w32  <= w12 when PROM(20 downto 18) = "010" else '0';   -- H
  w31  <= w12 when PROM(20 downto 18) = "011" else '0';   -- E
  w30  <= w12 when PROM(20 downto 18) = "100" else '0';   -- D
  w25  <= w12 when PROM(20 downto 18) = "101" else '0';   -- C
  w24  <= w12 when PROM(20 downto 18) = "110" else '0';   -- B
  w23  <= w12 when PROM(20 downto 18) = "111" else '0';   -- A

  -- =================================================================
  -- Multiplexores de registros y operandos
  -- =================================================================
  HL <= HR & LR;

  with PROM(20 downto 18) select DestReg <=          -- mux6
    MReg when "000", LR when "001", HR when "010", EReg when "011",
    DReg when "100", CReg when "101", BReg when "110", AReg when others;

  with PROM(17 downto 15) select SrceReg <=          -- mux7
    MReg when "000", LR when "001", HR when "010", EReg when "011",
    DReg when "100", CReg when "101", BReg when "110", AReg when others;

  op0 <= DestReg when PROM(23 downto 21) = "100" else zerox8;   -- mux8

  with PROM(9 downto 7) select w95 <=                -- mux9
    IRAM(7 downto 0)  when "100", IRAM(15 downto 8) when "101",
    IROM(7 downto 0)  when "110", IROM(15 downto 8) when "111",
    SrceReg when others;

  with PROM(9 downto 8) select w96 <=                -- mux11
    MReg when "00", MReg when "01", SrceReg when "10", DROM when others;

  w97 <= PROM(7 downto 0) when RRSP = '1' else SrceReg;      -- mux15
  w98 <= PV when PROM(9) = '1' else ioinp_s;                 -- mux14

  with PROM(23 downto 21) select op1 <=              -- mux10
    PROM(7 downto 0) when "000", w95 when "001", w96 when "010",
    w97 when "100", w98 when "101", zerox8 when others;

  -- =================================================================
  -- ALU
  -- =================================================================
  alu : process (op0, op1, CS)
    variable s : unsigned(8 downto 0);
  begin
    s := ('0' & unsigned(op0)) + ('0' & unsigned(op1));                     -- add4
    w107 <= std_logic_vector(s(7 downto 0)); C0 <= s(8);
    s := ('0' & unsigned(op0)) + ('0' & unsigned(not op1)) + 1;             -- sub0
    w110 <= std_logic_vector(s(7 downto 0)); C1 <= s(8);
    if CS = '1' then                                                       -- add5
      s := ('0' & unsigned(op0)) + ('0' & unsigned(op1)) + 1;
    else
      s := ('0' & unsigned(op0)) + ('0' & unsigned(op1));
    end if;
    w111 <= std_logic_vector(s(7 downto 0)); C2 <= s(8);
    if CS = '0' then                                                       -- sub1 (cin = not CS)
      s := ('0' & unsigned(op0)) + ('0' & unsigned(not op1)) + 1;
    else
      s := ('0' & unsigned(op0)) + ('0' & unsigned(not op1));
    end if;
    w112 <= std_logic_vector(s(7 downto 0)); C3 <= s(8);
  end process;
  w113 <= op0 and op1;                                        -- g63
  w114 <= op0 or op1;                                         -- g64
  w115 <= op0 xor op1;                                        -- g65
  w116 <= not op1;                                            -- g66
  w108 <= std_logic_vector(unsigned(op0) + 1);                -- a3
  w109 <= std_logic_vector(unsigned(op0) - 1);                -- s3

  with PROM(14 downto 11) select ALUR <=             -- mux21
    w107 when "0000", w110 when "0001", w111 when "0010", w112 when "0011",
    w113 when "0100", w114 when "0101", w115 when "0110", w116 when "0111",
    op0(6 downto 0) & zerox1 when "1000",
    zerox1 & op0(7 downto 1) when "1001",
    op0(6 downto 0) & CS     when "1010",
    CS & op0(7 downto 1)     when "1011",
    w108 when "1100", w109 when "1101",
    zerox8 when others;

  with PROM(14 downto 11) select w99 <=              -- mux18 (carry)
    C0 when "0000", w102 when "0001", C2 when "0010", w101 when "0011",
    op0(7) when "1000", op0(0) when "1001", op0(7) when "1010", op0(0) when "1011",
    CS when "1100", CS when "1101", onex1 when "1110",
    '0' when others;

  ALURX <= DestReg when w121 = '1' else ALUR;                 -- mux3

  -- comparadores de 16 bits (cmp0, cmp1) y flags indexados
  w10 <= HL when PROM(20) = '1' else PROM(15 downto 0);       -- mux27
  w11 <= HL when PROM(20) = '1' else IROM;                    -- mux28
  w104 <= '1' when IRAM = w10 else '0';
  w106 <= '1' when unsigned(IRAM) < unsigned(w10) else '0';
  w103 <= '1' when w11 = PROM(15 downto 0) else '0';
  w105 <= '1' when unsigned(w11) < unsigned(PROM(15 downto 0)) else '0';
  ZIREG <= w103 when PROM(18) = '1' else w104;                -- mux19
  CIREG <= w105 when PROM(18) = '1' else w106;                -- mux20
  w27 <= CIREG when CPIINDX = '1' else w99;                   -- mux16
  w36 <= ZIREG when CPIINDX = '1' else w100;                  -- mux17

  -- =================================================================
  -- Contador de programa, indices y punteros de pila
  -- =================================================================
  sel_w0 <= RETN & JUMP;
  sel_w1 <= PROM(17) & JUMP;
  sel_w2 <= PROM(17) & HLorPROM;
  sel_w5 <= PUSH & POP;
  sel_w9 <= CALL & RETN;
  sel_ma <= LS & S1O3;

  with sel_w0 select w0 <=   -- mux0
    ADRSr when "00", RAD when "10", zeroX16 when others;
  with sel_w1 select w1 <=        -- mux1
    PROM(15 downto 0) when "01", HL when "11", onex16 when others;
  w18 <= std_logic_vector(unsigned(w0) + unsigned(w1));       -- add0

  with sel_w2 select w2 <=    -- mux4
    HL when "00", PROM(15 downto 0) when "01", IRAM when others;
  with PROM(17 downto 16) select w3 <=                         -- mux5
    zeroX16 when "00", IRAM when "01", onex16 when "10", ffffx16 when others;
  w20 <= std_logic_vector(unsigned(w2) + unsigned(w3));       -- add1

  with sel_w2 select w6 <=    -- mux12
    HL when "00", PROM(15 downto 0) when "01", IROM when others;
  with PROM(17 downto 16) select w7 <=                         -- mux13
    zeroX16 when "00", IROM when "01", onex16 when "10", ffffx16 when others;
  w22 <= std_logic_vector(unsigned(w6) + unsigned(w7));       -- add6

  with sel_w5 select w5 <=             -- mux22
    two55x8 when "01", onex8 when "10", zerox8 when others;
  w34 <= std_logic_vector(unsigned(w128) + unsigned(w5));     -- add3
  with sel_w9 select w9 <=            -- mux24
    two55x8 when "01", onex8 when "10", zerox8 when others;
  w29 <= std_logic_vector(unsigned(w129) + unsigned(w9));     -- add7

  -- direccion de la RAM principal (mux2)
  with sel_ma select MADRS <=
    HL when "00", HL when "01", two55x8 & PROM(7 downto 0) when "10", IRAM when others;

  -- =================================================================
  -- Registros que en el original van con Clk0  (evento E0)
  -- =================================================================
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if Rst = '1' then
        IRAM <= (others => '0'); w128 <= (others => '0'); w129 <= (others => '0');
      elsif E0B = '1' then
        if w19 = '1' then IRAM <= w20; end if;                 -- ff6
        if w28 = '1' then w129 <= w29; end if;                 -- ffcr
        w128 <= w34;                                           -- ffpp
      end if;
    end if;
  end process;

  -- =================================================================
  -- Registros que en el original van con Clk1  (evento E1)
  -- =================================================================
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if Rst = '1' then
        ADRSr <= (others => '0'); IROM <= (others => '0');
        AReg <= (others => '0'); BReg <= (others => '0'); CReg <= (others => '0');
        DReg <= (others => '0'); EReg <= (others => '0'); HR <= (others => '0');
        LR <= (others => '0'); CS <= '0';
      elsif E1 = '1' then
        ADRSr <= w18;                                          -- ff5 (PC)
        if w21 = '1' then IROM <= w22; end if;                 -- ff7
        if w23 = '1' then AReg <= ALURX; end if;
        if w24 = '1' then BReg <= ALURX; end if;
        if w25 = '1' then CReg <= ALURX; end if;
        if w30 = '1' then DReg <= ALURX; end if;
        if w31 = '1' then EReg <= ALURX; end if;
        if w32 = '1' then HR   <= ALURX; end if;
        if w33 = '1' then LR   <= ALURX; end if;
        if w131 = '1' then CS  <= w27; end if;                 -- ffcarry
      end if;
    end if;
  end process;

  -- flag Z: en el original se captura en el flanco de BAJADA de Clk1 (E2)
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if Rst = '1' then
        zs <= '0';
      elsif ((ZMODE = 0 and E2 = '1') or (ZMODE = 1 and E1 = '1')) and w131 = '1' then
        zs <= w36;                                             -- ffzero
      end if;
    end if;
  end process;

  -- =================================================================
  -- Memorias (Block RAM). Lectura en E0, escritura en E1, igual que el
  -- original (direccion registrada, salida sin registrar).
  -- =================================================================
  -- PROM 2K x 24 (rom0) y DROM 4K x 8 (rom1)
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if E0 = '1' then
        PROM <= rom_p(to_integer(unsigned(ADRSr(PROM_ABITS-1 downto 0))));
      end if;
    end if;
  end process;
  process (CLOCK)
    variable d : std_logic_vector(7 downto 0);
  begin
    if rising_edge(CLOCK) then
      if E0B = '1' then
        d := rom_d(to_integer(unsigned(IROM(DROM_ABITS-1 downto 0))));
        if unsigned(IROM(15 downto DROM_ABITS)) /= 0 then d := x"00"; end if;
        DROM <= d;
      end if;
    end if;
  end process;

  -- RAM principal (ramm). Con RAM_FULL=false se implementan 2**RAM_ABITS
  -- bytes desde $0000 mas la pagina $FF00-$FFFF (variables del BASIC).
  ram_we <= E1 and MWEN;

  ram_full_g : if RAM_FULL generate
    ramm_i : entity work.ram_sdp
      generic map (AW => 16, DW => 8)
      port map (clk => CLOCK, we => ram_we, waddr => MADRS, din => ALURX,
                re => E0B, raddr => MADRS, dout => MReg);
  end generate;

  ram_small_g : if not RAM_FULL generate
    signal is_pg, we_main : std_logic;
  begin
    is_pg   <= '1' when MADRS(15 downto 8) = x"FF" else '0';
    we_main <= ram_we and not is_pg;
    ramm_i : entity work.ram_sdp
      generic map (AW => RAM_ABITS, DW => 8)
      port map (clk => CLOCK, we => we_main,
                waddr => MADRS(RAM_ABITS-1 downto 0), din => ALURX,
                re => E0B, raddr => MADRS(RAM_ABITS-1 downto 0), dout => mreg_main);
    process (CLOCK) begin
      if rising_edge(CLOCK) then
        if ram_we = '1' and is_pg = '1' then
          rampg(to_integer(unsigned(MADRS(7 downto 0)))) <= ALURX;
        end if;
        if E0B = '1' then
          mreg_pg    <= rampg(to_integer(unsigned(MADRS(7 downto 0))));
          ram_sel_pg <= is_pg;
        end if;
      end if;
    end process;
    MReg <= mreg_pg when ram_sel_pg = '1' else mreg_main;
  end generate;

  -- pila de datos PUSH/POP (rampp, 256 x 8)
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if E1 = '1' and PUSH = '1' then
        rampp(to_integer(unsigned(w128))) <= SrceReg;
      end if;
      if E0B = '1' then
        PV <= rampp(to_integer(unsigned(w128)));
      end if;
    end if;
  end process;

  -- pila de direcciones de retorno CALL/RET (ram0, 256 x 16)
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if E1 = '1' then
        if CALL = '1' then
          ram0(to_integer(unsigned(w129))) <= ADRSr;
        end if;
        if RDW_NEW and CALL = '1' then
          RAD <= ADRSr;
        else
          RAD <= ram0(to_integer(unsigned(w129)));
        end if;
      end if;
    end if;
  end process;

  -- =================================================================
  -- Puertos de E/S: puerto 0 = estado UART, 1 = dato UART, 2 = aleatorio
  -- =================================================================
  with PROM(0) select w119 <=                                  -- mux23
    txbusy_s & rcvavail & "000000" when '0', w117 when others;
  ioinp_s <= w120 when w118 = '1' else w119;                   -- mux25

  -- numero "aleatorio" 0..99 (sysclk/rndclk del original)
  process (CLOCK) begin
    if rising_edge(CLOCK) then
      rnd_div <= rnd_div + 1;
      if rnd_div = 0 then
        if rnd_cnt = 99 then rnd_cnt <= (others => '0'); else rnd_cnt <= rnd_cnt + 1; end if;
      end if;
    end if;
  end process;
  w120 <= std_logic_vector(rnd_cnt);

  -- =================================================================
  -- UART (UART.bdf): ff1 = peticion de transmision, ff0 = dato recibido
  -- =================================================================
  tx_start  <= E1 and us and PROM(0) and OUTI;
  rcv_clear <= E1 and us and PROM(0) and INP;

  process (CLOCK) begin
    if rising_edge(CLOCK) then
      if Rst = '1' or tx_done = '1' then
        tx_dv <= '0';
      elsif tx_start = '1' then
        tx_dv <= '1';
      end if;
      if Rst = '1' or rcv_clear = '1' then
        rcvavail <= '0';
      elsif rx_dv = '1' then
        rcvavail <= '1';
      end if;
    end if;
  end process;

  utx : entity work.UART_TX
    generic map (g_CLKS_PER_BIT => CLKS_PER_BIT)
    port map (i_Clk => CLOCK, i_TX_DV => tx_dv, i_TX_Byte => SrceReg,
              o_TX_Active => txbusy_s, o_TX_Serial => SerOut, o_TX_Done => tx_done);
  urx : entity work.UART_RX
    generic map (g_CLKS_PER_BIT => CLKS_PER_BIT)
    port map (i_Clk => CLOCK, i_RX_Serial => SerIn, o_RX_DV => rx_dv, o_RX_Byte => w117);

  -- =================================================================
  -- Salidas
  -- =================================================================
  Clk0    <= '1' when phase = "00" else '0';
  Clk1    <= '1' when phase = "10" else '0';
  IOR     <= INP and E1;
  IOW     <= OUTI and E1;
  txbusy  <= txbusy_s;
  ADRS    <= ADRSr;
  AReg32  <= AReg;
  HReg    <= HR;
  LReg    <= LR;
  ioinp   <= ioinp_s;
  IOOut   <= SrceReg;
  IOPort  <= PROM(7 downto 0);
  PROMout <= PROM;
end architecture;
