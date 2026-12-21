-- ============================================================================
-- tb_sap3_cpu.vhd : banco de prueba rapido de la CPU SAP-3 con su memoria
--   Ejecuta el ejemplo 12-1 precargado en 0800H (700 + 900) un estado T por
--   pulso de habilitacion y revisa: OUT 3 = 06H y luego 40H, HL = 0640H (1600),
--   SP regresa a E000H despues de CALL/RET y la CPU se detiene en HLT.
--   ModelSim:  cd <carpeta sim>   y luego   do sim_cpu.do
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_sap3_cpu is
end entity;

architecture sim of tb_sap3_cpu is
    signal clk     : std_logic := '0';
    signal clr     : std_logic := '1';
    signal en      : std_logic := '0';
    signal addr    : std_logic_vector(15 downto 0);
    signal q, din  : std_logic_vector(7 downto 0);
    signal we, in2_rd : std_logic;
    signal pc, sp  : std_logic_vector(15 downto 0);
    signal t       : std_logic_vector(4 downto 0);
    signal ir, a, b, c, d, e, h, l, f, out3, out4d : std_logic_vector(7 downto 0);
    signal halted, out3_ev, out4_ev : std_logic;
    signal estados : integer := 0;
    signal n_out   : integer := 0;
    signal out_1, out_2 : std_logic_vector(7 downto 0) := x"00";
    signal done    : boolean := false;
begin
    clk <= not clk after 10 ns when not done;   -- 50 MHz

    cpu : entity work.sap3_cpu
        port map (clk => clk, clr => clr, en => en, start_addr => x"0800", sw_in => x"5A",
                  in2_data => x"00", in2_empty => '1', in2_rd => in2_rd,
                  mem_addr => addr, mem_q => q, mem_we => we, mem_din => din,
                  pc_o => pc, sp_o => sp, t_o => t, ir_o => ir,
                  a_o => a, b_o => b, c_o => c, d_o => d, e_o => e, h_o => h, l_o => l,
                  f_o => f, halted => halted,
                  out3 => out3, out3_ev => out3_ev, out4_ev => out4_ev, out4_data => out4d);

    mem : entity work.sap3_memory
        port map (clk => clk, a_addr => addr, a_we => we, a_din => din, a_dout => q,
                  b_addr => x"0000", b_we => '0', b_din => x"00", b_dout => open);

    -- guarda los dos primeros valores enviados a OUT 03
    salida : process (clk)
    begin
        if rising_edge(clk) then
            if out3_ev = '1' then
                if n_out = 0 then out_1 <= out3; elsif n_out = 1 then out_2 <= out3; end if;
                n_out <= n_out + 1;
            end if;
        end if;
    end process;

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
        while halted = '0' and estados < 2000 loop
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
        revisar(n_out = 2, "se esperaban 2 OUT 03 y hubo " & integer'image(n_out));
        revisar(out_1 = x"06", "primer OUT 3 deberia ser 06H");
        revisar(out_2 = x"40", "segundo OUT 3 deberia ser 40H");
        revisar(h = x"06" and l = x"40", "HL deberia ser 0640H");
        revisar(sp = x"E000", "SP deberia regresar a E000H despues de RET");
        if errores = 0 then
            report "OK: 700 + 900 = 0640H (1600); OUT 3 = 06h y 40h; SP = E000; CPU detenida en HLT" severity note;
        else
            report "tb_sap3_cpu: HAY " & integer'image(errores) & " ERRORES" severity error;
        end if;
        done <= true;
        wait;
    end process;
end architecture;
