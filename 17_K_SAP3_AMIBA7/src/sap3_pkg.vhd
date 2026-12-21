-- ============================================================================
-- SAP-3 (Malvino & Brown, cap. 12) - paquete con la tabla de instrucciones
--   Tabla indexada por codigo de operacion (8085, apendice 6 del libro).
--   No incluye DAA, DI, EI, RIM, SIM ni RST (BCD e interrupciones); esos
--   codigos y los no definidos se ejecutan como NOP de 4 estados.
--   La usan la CPU (clase), el ensamblador, el desensamblador y el LCD.
--   ARCHIVO GENERADO por tools/sap3ref.py --vhdl  (no editar a mano)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;

package sap3_pkg is
    constant K_REG   : natural :=  0;
    constant K_X6    : natural :=  1;
    constant K_DAD   : natural :=  2;
    constant K_RDM   : natural :=  3;
    constant K_WRM   : natural :=  4;
    constant K_LDAX  : natural :=  5;
    constant K_STAX  : natural :=  6;
    constant K_INRM  : natural :=  7;
    constant K_IMM   : natural :=  8;
    constant K_MVIM  : natural :=  9;
    constant K_LXI   : natural := 10;
    constant K_JMP   : natural := 11;
    constant K_LDA   : natural := 12;
    constant K_STA   : natural := 13;
    constant K_LHLD  : natural := 14;
    constant K_SHLD  : natural := 15;
    constant K_CALL  : natural := 16;
    constant K_RET   : natural := 17;
    constant K_RCC   : natural := 18;
    constant K_PUSH  : natural := 19;
    constant K_POP   : natural := 20;
    constant K_XTHL  : natural := 21;
    constant K_IO    : natural := 22;
    constant K_HLT   : natural := 23;

    type ins_t is record
        v    : std_logic;               -- '1' instruccion valida
        name : string(1 to 4);          -- mnemonico
        o1   : string(1 to 3);          -- primer operando fijo (A..L, M, SP, PSW)
        o2   : character;               -- segundo operando fijo (MOV)
        imm  : natural range 0 to 2;    -- 0 sin dato, 1 byte, 2 direccion o dble
        k    : natural range 0 to 23;   -- clase de ejecucion
        st   : natural range 0 to 18;   -- estados T (con salto)
        nt   : natural range 0 to 18;   -- estados T (sin salto)
    end record;

    type table_t is array (0 to 255) of ins_t;

    constant TABLE : table_t := (
        16#00# => (v => '1', name => "NOP ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#01# => (v => '1', name => "LXI ", o1 => "B  ", o2 => ' ', imm => 2, k => 10, st => 10, nt => 10),
        16#02# => (v => '1', name => "STAX", o1 => "B  ", o2 => ' ', imm => 0, k =>  6, st =>  7, nt =>  7),
        16#03# => (v => '1', name => "INX ", o1 => "B  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#04# => (v => '1', name => "INR ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#05# => (v => '1', name => "DCR ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#06# => (v => '1', name => "MVI ", o1 => "B  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#07# => (v => '1', name => "RLC ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#08# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#09# => (v => '1', name => "DAD ", o1 => "B  ", o2 => ' ', imm => 0, k =>  2, st => 10, nt => 10),
        16#0A# => (v => '1', name => "LDAX", o1 => "B  ", o2 => ' ', imm => 0, k =>  5, st =>  7, nt =>  7),
        16#0B# => (v => '1', name => "DCX ", o1 => "B  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#0C# => (v => '1', name => "INR ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#0D# => (v => '1', name => "DCR ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#0E# => (v => '1', name => "MVI ", o1 => "C  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#0F# => (v => '1', name => "RRC ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#10# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#11# => (v => '1', name => "LXI ", o1 => "D  ", o2 => ' ', imm => 2, k => 10, st => 10, nt => 10),
        16#12# => (v => '1', name => "STAX", o1 => "D  ", o2 => ' ', imm => 0, k =>  6, st =>  7, nt =>  7),
        16#13# => (v => '1', name => "INX ", o1 => "D  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#14# => (v => '1', name => "INR ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#15# => (v => '1', name => "DCR ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#16# => (v => '1', name => "MVI ", o1 => "D  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#17# => (v => '1', name => "RAL ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#18# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#19# => (v => '1', name => "DAD ", o1 => "D  ", o2 => ' ', imm => 0, k =>  2, st => 10, nt => 10),
        16#1A# => (v => '1', name => "LDAX", o1 => "D  ", o2 => ' ', imm => 0, k =>  5, st =>  7, nt =>  7),
        16#1B# => (v => '1', name => "DCX ", o1 => "D  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#1C# => (v => '1', name => "INR ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#1D# => (v => '1', name => "DCR ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#1E# => (v => '1', name => "MVI ", o1 => "E  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#1F# => (v => '1', name => "RAR ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#20# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#21# => (v => '1', name => "LXI ", o1 => "H  ", o2 => ' ', imm => 2, k => 10, st => 10, nt => 10),
        16#22# => (v => '1', name => "SHLD", o1 => "   ", o2 => ' ', imm => 2, k => 15, st => 16, nt => 16),
        16#23# => (v => '1', name => "INX ", o1 => "H  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#24# => (v => '1', name => "INR ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#25# => (v => '1', name => "DCR ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#26# => (v => '1', name => "MVI ", o1 => "H  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#27# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#28# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#29# => (v => '1', name => "DAD ", o1 => "H  ", o2 => ' ', imm => 0, k =>  2, st => 10, nt => 10),
        16#2A# => (v => '1', name => "LHLD", o1 => "   ", o2 => ' ', imm => 2, k => 14, st => 16, nt => 16),
        16#2B# => (v => '1', name => "DCX ", o1 => "H  ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#2C# => (v => '1', name => "INR ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#2D# => (v => '1', name => "DCR ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#2E# => (v => '1', name => "MVI ", o1 => "L  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#2F# => (v => '1', name => "CMA ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#30# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#31# => (v => '1', name => "LXI ", o1 => "SP ", o2 => ' ', imm => 2, k => 10, st => 10, nt => 10),
        16#32# => (v => '1', name => "STA ", o1 => "   ", o2 => ' ', imm => 2, k => 13, st => 13, nt => 13),
        16#33# => (v => '1', name => "INX ", o1 => "SP ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#34# => (v => '1', name => "INR ", o1 => "M  ", o2 => ' ', imm => 0, k =>  7, st => 10, nt => 10),
        16#35# => (v => '1', name => "DCR ", o1 => "M  ", o2 => ' ', imm => 0, k =>  7, st => 10, nt => 10),
        16#36# => (v => '1', name => "MVI ", o1 => "M  ", o2 => ' ', imm => 1, k =>  9, st => 10, nt => 10),
        16#37# => (v => '1', name => "STC ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#38# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#39# => (v => '1', name => "DAD ", o1 => "SP ", o2 => ' ', imm => 0, k =>  2, st => 10, nt => 10),
        16#3A# => (v => '1', name => "LDA ", o1 => "   ", o2 => ' ', imm => 2, k => 12, st => 13, nt => 13),
        16#3B# => (v => '1', name => "DCX ", o1 => "SP ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#3C# => (v => '1', name => "INR ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#3D# => (v => '1', name => "DCR ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#3E# => (v => '1', name => "MVI ", o1 => "A  ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#3F# => (v => '1', name => "CMC ", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#40# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#41# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#42# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#43# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#44# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#45# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#46# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#47# => (v => '1', name => "MOV ", o1 => "B  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#48# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#49# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#4A# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#4B# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#4C# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#4D# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#4E# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#4F# => (v => '1', name => "MOV ", o1 => "C  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#50# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#51# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#52# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#53# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#54# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#55# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#56# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#57# => (v => '1', name => "MOV ", o1 => "D  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#58# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#59# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#5A# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#5B# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#5C# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#5D# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#5E# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#5F# => (v => '1', name => "MOV ", o1 => "E  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#60# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#61# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#62# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#63# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#64# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#65# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#66# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#67# => (v => '1', name => "MOV ", o1 => "H  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#68# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#69# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#6A# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#6B# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#6C# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#6D# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#6E# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#6F# => (v => '1', name => "MOV ", o1 => "L  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#70# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'B', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#71# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'C', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#72# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'D', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#73# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'E', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#74# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'H', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#75# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'L', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#76# => (v => '1', name => "HLT ", o1 => "   ", o2 => ' ', imm => 0, k => 23, st =>  5, nt =>  5),
        16#77# => (v => '1', name => "MOV ", o1 => "M  ", o2 => 'A', imm => 0, k =>  4, st =>  7, nt =>  7),
        16#78# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'B', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#79# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'C', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#7A# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'D', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#7B# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'E', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#7C# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'H', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#7D# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'L', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#7E# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'M', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#7F# => (v => '1', name => "MOV ", o1 => "A  ", o2 => 'A', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#80# => (v => '1', name => "ADD ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#81# => (v => '1', name => "ADD ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#82# => (v => '1', name => "ADD ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#83# => (v => '1', name => "ADD ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#84# => (v => '1', name => "ADD ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#85# => (v => '1', name => "ADD ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#86# => (v => '1', name => "ADD ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#87# => (v => '1', name => "ADD ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#88# => (v => '1', name => "ADC ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#89# => (v => '1', name => "ADC ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#8A# => (v => '1', name => "ADC ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#8B# => (v => '1', name => "ADC ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#8C# => (v => '1', name => "ADC ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#8D# => (v => '1', name => "ADC ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#8E# => (v => '1', name => "ADC ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#8F# => (v => '1', name => "ADC ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#90# => (v => '1', name => "SUB ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#91# => (v => '1', name => "SUB ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#92# => (v => '1', name => "SUB ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#93# => (v => '1', name => "SUB ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#94# => (v => '1', name => "SUB ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#95# => (v => '1', name => "SUB ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#96# => (v => '1', name => "SUB ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#97# => (v => '1', name => "SUB ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#98# => (v => '1', name => "SBB ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#99# => (v => '1', name => "SBB ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#9A# => (v => '1', name => "SBB ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#9B# => (v => '1', name => "SBB ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#9C# => (v => '1', name => "SBB ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#9D# => (v => '1', name => "SBB ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#9E# => (v => '1', name => "SBB ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#9F# => (v => '1', name => "SBB ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A0# => (v => '1', name => "ANA ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A1# => (v => '1', name => "ANA ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A2# => (v => '1', name => "ANA ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A3# => (v => '1', name => "ANA ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A4# => (v => '1', name => "ANA ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A5# => (v => '1', name => "ANA ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A6# => (v => '1', name => "ANA ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#A7# => (v => '1', name => "ANA ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A8# => (v => '1', name => "XRA ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#A9# => (v => '1', name => "XRA ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#AA# => (v => '1', name => "XRA ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#AB# => (v => '1', name => "XRA ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#AC# => (v => '1', name => "XRA ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#AD# => (v => '1', name => "XRA ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#AE# => (v => '1', name => "XRA ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#AF# => (v => '1', name => "XRA ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B0# => (v => '1', name => "ORA ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B1# => (v => '1', name => "ORA ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B2# => (v => '1', name => "ORA ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B3# => (v => '1', name => "ORA ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B4# => (v => '1', name => "ORA ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B5# => (v => '1', name => "ORA ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B6# => (v => '1', name => "ORA ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#B7# => (v => '1', name => "ORA ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B8# => (v => '1', name => "CMP ", o1 => "B  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#B9# => (v => '1', name => "CMP ", o1 => "C  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#BA# => (v => '1', name => "CMP ", o1 => "D  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#BB# => (v => '1', name => "CMP ", o1 => "E  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#BC# => (v => '1', name => "CMP ", o1 => "H  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#BD# => (v => '1', name => "CMP ", o1 => "L  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#BE# => (v => '1', name => "CMP ", o1 => "M  ", o2 => ' ', imm => 0, k =>  3, st =>  7, nt =>  7),
        16#BF# => (v => '1', name => "CMP ", o1 => "A  ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#C0# => (v => '1', name => "RNZ ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#C1# => (v => '1', name => "POP ", o1 => "B  ", o2 => ' ', imm => 0, k => 20, st => 10, nt => 10),
        16#C2# => (v => '1', name => "JNZ ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#C3# => (v => '1', name => "JMP ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt => 10),
        16#C4# => (v => '1', name => "CNZ ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#C5# => (v => '1', name => "PUSH", o1 => "B  ", o2 => ' ', imm => 0, k => 19, st => 12, nt => 12),
        16#C6# => (v => '1', name => "ADI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#C7# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#C8# => (v => '1', name => "RZ  ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#C9# => (v => '1', name => "RET ", o1 => "   ", o2 => ' ', imm => 0, k => 17, st => 10, nt => 10),
        16#CA# => (v => '1', name => "JZ  ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#CB# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#CC# => (v => '1', name => "CZ  ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#CD# => (v => '1', name => "CALL", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt => 18),
        16#CE# => (v => '1', name => "ACI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#CF# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#D0# => (v => '1', name => "RNC ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#D1# => (v => '1', name => "POP ", o1 => "D  ", o2 => ' ', imm => 0, k => 20, st => 10, nt => 10),
        16#D2# => (v => '1', name => "JNC ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#D3# => (v => '1', name => "OUT ", o1 => "   ", o2 => ' ', imm => 1, k => 22, st => 10, nt => 10),
        16#D4# => (v => '1', name => "CNC ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#D5# => (v => '1', name => "PUSH", o1 => "D  ", o2 => ' ', imm => 0, k => 19, st => 12, nt => 12),
        16#D6# => (v => '1', name => "SUI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#D7# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#D8# => (v => '1', name => "RC  ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#D9# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#DA# => (v => '1', name => "JC  ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#DB# => (v => '1', name => "IN  ", o1 => "   ", o2 => ' ', imm => 1, k => 22, st => 10, nt => 10),
        16#DC# => (v => '1', name => "CC  ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#DD# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#DE# => (v => '1', name => "SBI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#DF# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#E0# => (v => '1', name => "RPO ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#E1# => (v => '1', name => "POP ", o1 => "H  ", o2 => ' ', imm => 0, k => 20, st => 10, nt => 10),
        16#E2# => (v => '1', name => "JPO ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#E3# => (v => '1', name => "XTHL", o1 => "   ", o2 => ' ', imm => 0, k => 21, st => 16, nt => 16),
        16#E4# => (v => '1', name => "CPO ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#E5# => (v => '1', name => "PUSH", o1 => "H  ", o2 => ' ', imm => 0, k => 19, st => 12, nt => 12),
        16#E6# => (v => '1', name => "ANI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#E7# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#E8# => (v => '1', name => "RPE ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#E9# => (v => '1', name => "PCHL", o1 => "   ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#EA# => (v => '1', name => "JPE ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#EB# => (v => '1', name => "XCHG", o1 => "   ", o2 => ' ', imm => 0, k =>  0, st =>  4, nt =>  4),
        16#EC# => (v => '1', name => "CPE ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#ED# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#EE# => (v => '1', name => "XRI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#EF# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#F0# => (v => '1', name => "RP  ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#F1# => (v => '1', name => "POP ", o1 => "PSW", o2 => ' ', imm => 0, k => 20, st => 10, nt => 10),
        16#F2# => (v => '1', name => "JP  ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#F3# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#F4# => (v => '1', name => "CP  ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#F5# => (v => '1', name => "PUSH", o1 => "PSW", o2 => ' ', imm => 0, k => 19, st => 12, nt => 12),
        16#F6# => (v => '1', name => "ORI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#F7# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#F8# => (v => '1', name => "RM  ", o1 => "   ", o2 => ' ', imm => 0, k => 18, st => 12, nt =>  6),
        16#F9# => (v => '1', name => "SPHL", o1 => "   ", o2 => ' ', imm => 0, k =>  1, st =>  6, nt =>  6),
        16#FA# => (v => '1', name => "JM  ", o1 => "   ", o2 => ' ', imm => 2, k => 11, st => 10, nt =>  7),
        16#FB# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#FC# => (v => '1', name => "CM  ", o1 => "   ", o2 => ' ', imm => 2, k => 16, st => 18, nt =>  9),
        16#FD# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4),
        16#FE# => (v => '1', name => "CPI ", o1 => "   ", o2 => ' ', imm => 1, k =>  8, st =>  7, nt =>  7),
        16#FF# => (v => '0', name => "??? ", o1 => "   ", o2 => ' ', imm => 0, k => 0, st => 4, nt => 4)
    );

    function ins_of (op : byte_t) return ins_t;
end package;

package body sap3_pkg is
    function ins_of (op : byte_t) return ins_t is
    begin
        return TABLE(to_integer(unsigned(op)));
    end function;
end package body;
