-- risc8.vhd  (Z.4)
-- Procesador RISC de un ciclo: cada instruccion se busca, decodifica y
-- ejecuta en un solo periodo de reloj (CPI = 1). 8 registros de 8 bits
-- (r0 vale siempre 0), arquitectura de carga y almacenamiento: solo LW y SW
-- tocan la memoria de datos; la ALU solo opera entre registros.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.programa_pkg.all;

entity risc8 is
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    en      : in  std_logic;                       -- '1' = ejecuta una instruccion por ciclo
    sel_reg : in  std_logic_vector(2 downto 0);
    reg_out : out std_logic_vector(7 downto 0);    -- registro elegido
    resul   : out std_logic_vector(7 downto 0);    -- M[20]
    pc_out  : out std_logic_vector(7 downto 0);
    ir_out  : out std_logic_vector(15 downto 0);   -- instruccion en ejecucion
    ciclos  : out unsigned(15 downto 0);
    halt    : out std_logic
  );
end entity risc8;

architecture uniciclo of risc8 is
  type regs_t is array (0 to 7) of unsigned(7 downto 0);
  signal R : regs_t := (others => (others => '0'));

  type dmem_t is array (0 to 255) of unsigned(7 downto 0);
  function init_dmem return dmem_t is
    variable m : dmem_t := (others => (others => '0'));
  begin
    m(16) := to_unsigned(12, 8);  m(17) := to_unsigned(7, 8);
    m(18) := to_unsigned(30, 8);  m(19) := to_unsigned(25, 8);
    return m;
  end function;
  signal M : dmem_t := init_dmem;

  signal pc     : unsigned(7 downto 0) := (others => '0');
  signal parado : std_logic := '0';
  signal n_cyc  : unsigned(15 downto 0) := (others => '0');

  signal ir     : std_logic_vector(15 downto 0);
  signal op     : std_logic_vector(3 downto 0);
  signal rd, rs, rt : integer range 0 to 7;
  signal imm    : unsigned(7 downto 0);            -- imm6 extendido con signo
  signal a, b, alu, dir : unsigned(7 downto 0);
begin
  -- busqueda y decodificacion (combinacional)
  ir  <= PROGRAMA(to_integer(pc));
  op  <= ir(15 downto 12);
  rd  <= to_integer(unsigned(ir(11 downto 9)));
  rs  <= to_integer(unsigned(ir(8 downto 6)));
  rt  <= to_integer(unsigned(ir(5 downto 3)));
  imm <= unsigned(resize(signed(ir(5 downto 0)), 8));
  a   <= R(rs);
  b   <= R(rt);
  dir <= a + imm;                                  -- direccion de LW y SW

  with op select
    alu <= a + b   when x"0",
           a - b   when x"1",
           a and b when x"2",
           a or b  when x"3",
           a + imm when others;                    -- ADDI

  -- ejecucion y escritura (un flanco por instruccion)
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        pc <= (others => '0'); parado <= '0'; n_cyc <= (others => '0');
        R  <= (others => (others => '0'));
      elsif en = '1' and parado = '0' then
        n_cyc <= n_cyc + 1;
        pc    <= pc + 1;                           -- por omision
        case op is
          when x"0" | x"1" | x"2" | x"3" | x"4" =>
            if rd /= 0 then R(rd) <= alu; end if;
          when x"5" =>                               -- LW
            if rd /= 0 then R(rd) <= M(to_integer(dir)); end if;
          when x"6" =>                               -- SW
            M(to_integer(dir)) <= R(rd);
          when x"7" =>                               -- BEQ
            if R(rd) = R(rs) then pc <= pc + 1 + imm; end if;
          when x"8" =>                               -- J
            pc <= unsigned(ir(7 downto 0));
          when x"F" =>                               -- HALT
            parado <= '1';
            pc     <= pc;
          when others =>                             -- NOP
            null;
        end case;
      end if;
    end if;
  end process;

  reg_out <= std_logic_vector(R(to_integer(unsigned(sel_reg))));
  resul   <= std_logic_vector(M(20));
  pc_out  <= std_logic_vector(pc);
  ir_out  <= ir;
  ciclos  <= n_cyc;
  halt    <= parado;
end architecture uniciclo;
