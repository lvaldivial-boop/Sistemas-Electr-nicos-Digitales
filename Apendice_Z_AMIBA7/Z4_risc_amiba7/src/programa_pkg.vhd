-- programa_pkg.vhd  (Z.4)
-- Programa de la ROM de instrucciones del RISC-8: suma de un arreglo de 4
-- bytes guardado en las direcciones 16 a 19 de la memoria de datos; el
-- resultado queda en la direccion 20 y en r3.
--
-- Formato de instruccion (16 bits):
--   R: op(15..12) rd(11..9) rs(8..6) rt(5..3) 000      ADD SUB AND OR
--   I: op(15..12) rd(11..9) rs(8..6) imm(5..0)          ADDI LW SW BEQ (imm con signo)
--   J: op(15..12) direccion(11..0)                      J
-- Codigos: 0 ADD, 1 SUB, 2 AND, 3 OR, 4 ADDI, 5 LW, 6 SW, 7 BEQ, 8 J, F HALT
--   LW  rd, imm(rs)   rd <- M[rs + imm]
--   SW  rd, imm(rs)   M[rs + imm] <- rd
--   BEQ rd, rs, imm   si rd = rs entonces pc <- pc + 1 + imm
library ieee;
use ieee.std_logic_1164.all;

package programa_pkg is
  type rom_t is array (0 to 255) of std_logic_vector(15 downto 0);
  constant PROGRAMA : rom_t := (
     0 => x"4210",   -- ADDI 1, 0, 16    r1 = 16       puntero al arreglo
     1 => x"4404",   -- ADDI 2, 0, 4     r2 = 4        contador
     2 => x"4600",   -- ADDI 3, 0, 0     r3 = 0        suma
     3 => x"5840",   -- LW 4, 1, 0       lazo: r4 = M[r1]
     4 => x"06E0",   -- ADD 3, 3, 4      r3 = r3 + r4
     5 => x"4241",   -- ADDI 1, 1, 1     r1 = r1 + 1
     6 => x"44BF",   -- ADDI 2, 2, -1    r2 = r2 - 1
     7 => x"7401",   -- BEQ 2, 0, 1      si r2 = 0 salta a 9
     8 => x"8003",   -- J 3              vuelve al lazo
     9 => x"6640",   -- SW 3, 1, 0       M[r1] = r3   (direccion 20)
    10 => x"F000",   -- HALT             fin
    others => x"F000");
end package programa_pkg;
