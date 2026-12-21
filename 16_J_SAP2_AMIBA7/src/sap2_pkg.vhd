-- ============================================================================
-- SAP-2 (Malvino & Brown, cap. 11) - paquete con la tabla de instrucciones
--   42 instrucciones del libro + NOP, con los codigos de operacion del 8085.
--   La misma tabla la usan el ensamblador, el desensamblador y la LCD.
--   (Generada desde el modelo de referencia sap2ref.py)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.sap1_util_pkg.all;     -- byte_t, ch(), hex_ascii(), to_bcd()...

package sap2_pkg is

    type ins_t is record
        name : string(1 to 4);   -- mnemonico (relleno con espacios)
        r1   : character;        -- registro 1 (A, B, C o espacio)
        r2   : character;        -- registro 2 (solo MOV)
        imm  : natural range 0 to 2;   -- 0 sin dato, 1 byte, 2 direccion
        opc  : byte_t;           -- codigo de operacion
        st   : natural range 0 to 18;  -- estados T (salto tomado)
    end record;

    constant N_INS : natural := 43;
    type table_t is array (0 to N_INS - 1) of ins_t;

    constant TABLE : table_t := (
         0 => (name => "ADD ", r1 => 'B', r2 => ' ', imm => 0, opc => x"80", st =>  4),
         1 => (name => "ADD ", r1 => 'C', r2 => ' ', imm => 0, opc => x"81", st =>  4),
         2 => (name => "ANA ", r1 => 'B', r2 => ' ', imm => 0, opc => x"A0", st =>  4),
         3 => (name => "ANA ", r1 => 'C', r2 => ' ', imm => 0, opc => x"A1", st =>  4),
         4 => (name => "ANI ", r1 => ' ', r2 => ' ', imm => 1, opc => x"E6", st =>  7),
         5 => (name => "CALL", r1 => ' ', r2 => ' ', imm => 2, opc => x"CD", st => 18),
         6 => (name => "CMA ", r1 => ' ', r2 => ' ', imm => 0, opc => x"2F", st =>  4),
         7 => (name => "DCR ", r1 => 'A', r2 => ' ', imm => 0, opc => x"3D", st =>  4),
         8 => (name => "DCR ", r1 => 'B', r2 => ' ', imm => 0, opc => x"05", st =>  4),
         9 => (name => "DCR ", r1 => 'C', r2 => ' ', imm => 0, opc => x"0D", st =>  4),
        10 => (name => "HLT ", r1 => ' ', r2 => ' ', imm => 0, opc => x"76", st =>  5),
        11 => (name => "IN  ", r1 => ' ', r2 => ' ', imm => 1, opc => x"DB", st => 10),
        12 => (name => "INR ", r1 => 'A', r2 => ' ', imm => 0, opc => x"3C", st =>  4),
        13 => (name => "INR ", r1 => 'B', r2 => ' ', imm => 0, opc => x"04", st =>  4),
        14 => (name => "INR ", r1 => 'C', r2 => ' ', imm => 0, opc => x"0C", st =>  4),
        15 => (name => "JM  ", r1 => ' ', r2 => ' ', imm => 2, opc => x"FA", st => 10),
        16 => (name => "JMP ", r1 => ' ', r2 => ' ', imm => 2, opc => x"C3", st => 10),
        17 => (name => "JNZ ", r1 => ' ', r2 => ' ', imm => 2, opc => x"C2", st => 10),
        18 => (name => "JZ  ", r1 => ' ', r2 => ' ', imm => 2, opc => x"CA", st => 10),
        19 => (name => "LDA ", r1 => ' ', r2 => ' ', imm => 2, opc => x"3A", st => 13),
        20 => (name => "MOV ", r1 => 'A', r2 => 'B', imm => 0, opc => x"78", st =>  4),
        21 => (name => "MOV ", r1 => 'A', r2 => 'C', imm => 0, opc => x"79", st =>  4),
        22 => (name => "MOV ", r1 => 'B', r2 => 'A', imm => 0, opc => x"47", st =>  4),
        23 => (name => "MOV ", r1 => 'B', r2 => 'C', imm => 0, opc => x"41", st =>  4),
        24 => (name => "MOV ", r1 => 'C', r2 => 'A', imm => 0, opc => x"4F", st =>  4),
        25 => (name => "MOV ", r1 => 'C', r2 => 'B', imm => 0, opc => x"48", st =>  4),
        26 => (name => "MVI ", r1 => 'A', r2 => ' ', imm => 1, opc => x"3E", st =>  7),
        27 => (name => "MVI ", r1 => 'B', r2 => ' ', imm => 1, opc => x"06", st =>  7),
        28 => (name => "MVI ", r1 => 'C', r2 => ' ', imm => 1, opc => x"0E", st =>  7),
        29 => (name => "NOP ", r1 => ' ', r2 => ' ', imm => 0, opc => x"00", st =>  4),
        30 => (name => "ORA ", r1 => 'B', r2 => ' ', imm => 0, opc => x"B0", st =>  4),
        31 => (name => "ORA ", r1 => 'C', r2 => ' ', imm => 0, opc => x"B1", st =>  4),
        32 => (name => "ORI ", r1 => ' ', r2 => ' ', imm => 1, opc => x"F6", st =>  7),
        33 => (name => "OUT ", r1 => ' ', r2 => ' ', imm => 1, opc => x"D3", st => 10),
        34 => (name => "RAL ", r1 => ' ', r2 => ' ', imm => 0, opc => x"17", st =>  4),
        35 => (name => "RAR ", r1 => ' ', r2 => ' ', imm => 0, opc => x"1F", st =>  4),
        36 => (name => "RET ", r1 => ' ', r2 => ' ', imm => 0, opc => x"C9", st => 10),
        37 => (name => "STA ", r1 => ' ', r2 => ' ', imm => 2, opc => x"32", st => 13),
        38 => (name => "SUB ", r1 => 'B', r2 => ' ', imm => 0, opc => x"90", st =>  4),
        39 => (name => "SUB ", r1 => 'C', r2 => ' ', imm => 0, opc => x"91", st =>  4),
        40 => (name => "XRA ", r1 => 'B', r2 => ' ', imm => 0, opc => x"A8", st =>  4),
        41 => (name => "XRA ", r1 => 'C', r2 => ' ', imm => 0, opc => x"A9", st =>  4),
        42 => (name => "XRI ", r1 => ' ', r2 => ' ', imm => 1, opc => x"EE", st =>  7)
    );

    -- indice de la instruccion con ese codigo, o N_INS si no existe
    function find_op (op : byte_t) return natural;
    -- caracter i (1..4) de un mnemonico como byte ASCII
    function nm_char (i : natural; k : natural) return byte_t;
end package;

package body sap2_pkg is
    function find_op (op : byte_t) return natural is
    begin
        for i in 0 to N_INS - 1 loop
            if TABLE(i).opc = op then
                return i;
            end if;
        end loop;
        return N_INS;
    end function;

    function nm_char (i : natural; k : natural) return byte_t is
    begin
        if i < N_INS then
            return ch(TABLE(i).name(k));
        end if;
        return ch('?');
    end function;
end package body;
