-- ============================================================================
-- SAP-1 : Controlador-secuenciador
--   Contador en anillo de 6 estados T1..T6 (cambia en el flanco NEGATIVO)
--   Matriz de control -> palabra de control de 12 bits:
--
--      CON = Cp Ep Lm' CE' Li' Ei' La' Ea Su Eu Lb' Lo'
--             11 10  9   8   7   6   5  4  3  2  1   0
--
--   Valores hexadecimales (igual que en el libro):
--      Fetch  T1 = 5E3H (estado de direccion)
--             T2 = BE3H (estado de incremento)
--             T3 = 263H (estado de memoria)
--      LDA    T4 = 1A3H  T5 = 2C3H  T6 = 3E3H
--      ADD    T4 = 1A3H  T5 = 2E1H  T6 = 3C7H
--      SUB    T4 = 1A3H  T5 = 2E1H  T6 = 3CFH
--      OUT    T4 = 3F2H  T5 = 3E3H  T6 = 3E3H
--      HLT    detiene el reloj en T4
--      NOP    = 3E3H
--
--   Opcodes: LDA 0000, ADD 0001, SUB 0010, OUT 1110, HLT 1111
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity controller_sequencer is
    port (
        clk    : in  std_logic;
        en_f   : in  std_logic;   -- habilitacion "flanco negativo"
        en_r   : in  std_logic;   -- habilitacion "flanco positivo"
        clr    : in  std_logic;
        opcode : in  std_logic_vector(3 downto 0);
        con    : out std_logic_vector(11 downto 0);
        t_ring : out std_logic_vector(5 downto 0);  -- T6..T1 (one-hot)
        halt   : out std_logic
    );
end entity;

architecture rtl of controller_sequencer is
    constant OP_LDA : std_logic_vector(3 downto 0) := "0000";
    constant OP_ADD : std_logic_vector(3 downto 0) := "0001";
    constant OP_SUB : std_logic_vector(3 downto 0) := "0010";
    constant OP_OUT : std_logic_vector(3 downto 0) := "1110";
    constant OP_HLT : std_logic_vector(3 downto 0) := "1111";

    constant C_NOP : std_logic_vector(11 downto 0) := x"3E3";

    signal ring   : std_logic_vector(5 downto 0) := "000001"; -- bit0 = T1
    signal halt_r : std_logic := '0';
begin
    -- Contador en anillo (flanco negativo)
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                ring <= "000001";
            elsif en_f = '1' and halt_r = '0' then
                ring <= ring(4 downto 0) & ring(5);
            end if;
        end if;
    end process;

    -- Bandera HLT: se activa cuando en T4 la instruccion es HLT
    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                halt_r <= '0';
            elsif en_r = '1' and ring(3) = '1' and opcode = OP_HLT then
                halt_r <= '1';
            end if;
        end if;
    end process;

    -- Matriz de control
    process (ring, opcode)
    begin
        con <= C_NOP;
        if ring(0) = '1' then                -- T1
            con <= x"5E3";
        elsif ring(1) = '1' then             -- T2
            con <= x"BE3";
        elsif ring(2) = '1' then             -- T3
            con <= x"263";
        elsif ring(3) = '1' then             -- T4
            case opcode is
                when OP_LDA | OP_ADD | OP_SUB => con <= x"1A3";
                when OP_OUT                   => con <= x"3F2";
                when others                   => con <= C_NOP;
            end case;
        elsif ring(4) = '1' then             -- T5
            case opcode is
                when OP_LDA          => con <= x"2C3";
                when OP_ADD | OP_SUB => con <= x"2E1";
                when others          => con <= C_NOP;
            end case;
        elsif ring(5) = '1' then             -- T6
            case opcode is
                when OP_ADD => con <= x"3C7";
                when OP_SUB => con <= x"3CF";
                when others => con <= C_NOP;
            end case;
        end if;
    end process;

    t_ring <= ring;
    halt   <= halt_r;
end architecture;
