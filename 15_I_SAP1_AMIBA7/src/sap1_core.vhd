-- ============================================================================
-- SAP-1 : Nucleo completo (Fig. 10-1 del libro)  -- version VHDL estructural
--   Es exactamente el mismo circuito que quartus/sap1_core.bdf (esquematico).
--
--   El bus W de 8 bits del libro usa buffers de tres estados; dentro de un
--   FPGA se implementa con el multiplexor w_bus_mux.
--   Reloj: en_r = flanco positivo (cargan registros), en_f = flanco negativo
--   (avanza el contador en anillo). Todo corre con el reloj de 50 MHz.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity sap1_core is
    port (
        clk       : in  std_logic;
        clr       : in  std_logic;
        en_r      : in  std_logic;
        en_f      : in  std_logic;
        prog_we   : in  std_logic;
        prog_addr : in  std_logic_vector(3 downto 0);
        prog_din  : in  std_logic_vector(7 downto 0);
        mon_addr  : in  std_logic_vector(3 downto 0);
        mon_data  : out std_logic_vector(7 downto 0);
        ser_addr  : in  std_logic_vector(3 downto 0);
        ser_data  : out std_logic_vector(7 downto 0);
        out_reg   : out std_logic_vector(7 downto 0);
        pc_val    : out std_logic_vector(3 downto 0);
        acc_val   : out std_logic_vector(7 downto 0);
        b_val     : out std_logic_vector(7 downto 0);
        ir_val    : out std_logic_vector(7 downto 0);
        out_ld    : out std_logic;
        w_bus_val : out std_logic_vector(7 downto 0);
        t_ring    : out std_logic_vector(5 downto 0);
        halted    : out std_logic
    );
end entity;

architecture structural of sap1_core is
    -- Palabra de control:  Cp Ep Lm' CE' Li' Ei' La' Ea Su Eu Lb' Lo'
    --                      11 10  9   8   7   6   5  4  3  2  1   0
    signal con     : std_logic_vector(11 downto 0);
    signal w_bus   : std_logic_vector(7 downto 0);
    signal pc      : std_logic_vector(3 downto 0);
    signal mar_q   : std_logic_vector(3 downto 0);
    signal ram_q   : std_logic_vector(7 downto 0);
    signal opcode  : std_logic_vector(3 downto 0);
    signal operand : std_logic_vector(3 downto 0);
    signal acc_q   : std_logic_vector(7 downto 0);
    signal b_q     : std_logic_vector(7 downto 0);
    signal alu_s   : std_logic_vector(7 downto 0);
    signal halt    : std_logic;
    signal en_r_g  : std_logic;
begin
    u_gate : entity work.halt_gate
        port map (en_r => en_r, halt => halt, lo_n => con(0),
                  en_r_g => en_r_g, out_ld => out_ld);

    u_bus : entity work.w_bus_mux
        port map (ep => con(10), ce_n => con(8), ei_n => con(6), ea => con(4), eu => con(2),
                  pc => pc, ram_q => ram_q, operand => operand, acc => acc_q, alu => alu_s,
                  w_bus => w_bus);

    u_pc : entity work.program_counter
        port map (clk => clk, en_r => en_r_g, clr => clr, cp => con(11), pc_out => pc);

    u_mar : entity work.mar
        port map (clk => clk, en_r => en_r_g, clr => clr, lm_n => con(9),
                  w_bus => w_bus, addr_out => mar_q);

    u_ram : entity work.ram16x8
        port map (clk => clk, addr => mar_q, dout => ram_q,
                  prog_we => prog_we, prog_addr => prog_addr, prog_din => prog_din,
                  mon_addr => mon_addr, mon_dout => mon_data,
                  ser_addr => ser_addr, ser_dout => ser_data);

    u_ir : entity work.instruction_register
        port map (clk => clk, en_r => en_r_g, clr => clr, li_n => con(7),
                  w_bus => w_bus, opcode => opcode, operand => operand);

    u_ctrl : entity work.controller_sequencer
        port map (clk => clk, en_f => en_f, en_r => en_r_g, clr => clr,
                  opcode => opcode, con => con, t_ring => t_ring, halt => halt);

    u_acc : entity work.register8      -- Acumulador A
        port map (clk => clk, en_r => en_r_g, clr => clr, load_n => con(5),
                  d => w_bus, q => acc_q);

    u_alu : entity work.adder_subtractor
        port map (a => acc_q, b => b_q, su => con(3), s => alu_s);

    u_b : entity work.register8        -- Registro B
        port map (clk => clk, en_r => en_r_g, clr => clr, load_n => con(1),
                  d => w_bus, q => b_q);

    u_out : entity work.register8      -- Registro de salida
        port map (clk => clk, en_r => en_r_g, clr => clr, load_n => con(0),
                  d => w_bus, q => out_reg);

    pc_val    <= pc;
    acc_val   <= acc_q;
    b_val     <= b_q;
    ir_val    <= opcode & operand;
    w_bus_val <= w_bus;
    halted    <= halt;
end architecture;
