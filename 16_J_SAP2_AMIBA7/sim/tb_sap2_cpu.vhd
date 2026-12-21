-- ============================================================================
-- tb_sap2_cpu.vhd : banco de prueba rapido de la CPU SAP-2 con su memoria
--   Ejecuta la multiplicacion precargada en 0800H (12 x 8) un estado T por
--   pulso de habilitacion y revisa: OUT 3 = 60H, A = 60H, C = 00H, Z = 1, HLT.
--   Imprime cuantos estados T tardo el programa.
--   ModelSim:  cd <carpeta sim>   y luego   do sim_cpu.do
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sap2_cpu is
end entity;

architecture sim of tb_sap2_cpu is
    signal clk     : std_logic := '0';
    signal clr     : std_logic := '1';
    signal en      : std_logic := '0';
    signal addr    : std_logic_vector(15 downto 0);
    signal q, din  : std_logic_vector(7 downto 0);
    signal we      : std_logic;
    signal pc      : std_logic_vector(15 downto 0);
    signal t       : std_logic_vector(4 downto 0);
    signal ir, a, b, c, out3, out4d : std_logic_vector(7 downto 0);
    signal s, z, halted, out3_ev, out4_ev : std_logic;
    signal estados : integer := 0;
    signal done    : boolean := false;
begin
    clk <= not clk after 10 ns when not done;   -- 50 MHz

    cpu : entity work.sap2_cpu
        port map (clk => clk, clr => clr, en => en, start_addr => x"0800", sw_in => x"5A",
                  mem_addr => addr, mem_q => q, mem_we => we, mem_din => din,
                  pc_o => pc, t_o => t, ir_o => ir, a_o => a, b_o => b, c_o => c,
                  s_o => s, z_o => z, halted => halted,
                  out3 => out3, out3_ev => out3_ev, out4_ev => out4_ev, out4_data => out4d);

    mem : entity work.sap2_memory
        port map (clk => clk, a_addr => addr, a_we => we, a_din => din, a_dout => q,
                  b_addr => x"0000", b_we => '0', b_din => x"00", b_dout => open);

    stim : process
        variable errores : integer := 0;
        procedure revisar(cond : boolean; m : string) is
        begin
            if not cond then
                report "ERROR: " & m severity error;
                errores := errores + 1;
            end if;
        end procedure;
    begin
        wait for 100 ns;
        wait until rising_edge(clk);
        clr <= '0';
        -- un estado T cada 8 ciclos de reloj, hasta HLT (maximo 1000 estados)
        while halted = '0' and estados < 1000 loop
            for k in 1 to 7 loop
                wait until rising_edge(clk);
            end loop;
            en <= '1';
            wait until rising_edge(clk);
            en <= '0';
            estados <= estados + 1;
        end loop;
        for k in 1 to 8 loop
            wait until rising_edge(clk);
        end loop;

        report "Estados T hasta detenerse: " & integer'image(estados);
        revisar(halted = '1', "la CPU no llego a HLT");
        revisar(out3 = x"60", "OUT 3 = " & integer'image(to_integer(unsigned(out3))) & " (se esperaba 96)");
        revisar(a = x"60", "A no termino en 60H");
        revisar(c = x"00", "C no termino en 00H");
        revisar(z = '1', "Z deberia ser 1");
        if errores = 0 then
            report "OK: 12 x 8 = 60H (96); A=60 B=0C C=00 Z=1; CPU detenida en HLT" severity note;
        else
            report "tb_sap2_cpu: HAY " & integer'image(errores) & " ERRORES" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
