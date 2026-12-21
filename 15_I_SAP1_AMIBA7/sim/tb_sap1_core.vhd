-- ============================================================================
-- Banco de prueba del nucleo SAP-1
--   Ejecuta el programa precargado (16+20+24-4) y verifica OUT = 38H (56)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sap1_core is
end entity;

architecture sim of tb_sap1_core is
    signal clk     : std_logic := '0';
    signal clr     : std_logic := '1';
    signal en_r    : std_logic := '0';
    signal en_f    : std_logic := '0';
    signal out_reg, acc, b_val, ir_val, w_bus, mon_data, ser_data : std_logic_vector(7 downto 0);
    signal out_ld  : std_logic;
    signal pc      : std_logic_vector(3 downto 0);
    signal t_ring  : std_logic_vector(5 downto 0);
    signal halted  : std_logic;
    signal done    : boolean := false;
begin
    clk <= not clk after 10 ns when not done;   -- 50 MHz

    dut : entity work.sap1_core
        port map (clk => clk, clr => clr, en_r => en_r, en_f => en_f,
                  prog_we => '0', prog_addr => "0000", prog_din => x"00",
                  mon_addr => "0000", mon_data => mon_data,
                  ser_addr => "0000", ser_data => ser_data,
                  out_reg => out_reg, pc_val => pc, acc_val => acc,
                  b_val => b_val, ir_val => ir_val, out_ld => out_ld,
                  w_bus_val => w_bus, t_ring => t_ring, halted => halted);

    -- Genera ciclos de reloj SAP-1: pulso en_r, espera, pulso en_f, espera
    stim : process
    begin
        wait for 100 ns;
        wait until rising_edge(clk);
        clr <= '0';
        for i in 1 to 60 loop               -- 6 instrucciones x 6 estados = 36
            wait until rising_edge(clk); en_r <= '1';
            wait until rising_edge(clk); en_r <= '0';
            wait until rising_edge(clk);
            wait until rising_edge(clk); en_f <= '1';
            wait until rising_edge(clk); en_f <= '0';
            wait until rising_edge(clk);
        end loop;

        assert halted = '1'
            report "ERROR: la CPU no se detuvo con HLT" severity error;
        assert out_reg = x"38"
            report "ERROR: OUT = " & integer'image(to_integer(unsigned(out_reg))) &
                   " (se esperaba 56)" severity error;
        if halted = '1' and out_reg = x"38" then
            report "OK: OUT = 38H (56 decimal), CPU detenida en HLT" severity note;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
