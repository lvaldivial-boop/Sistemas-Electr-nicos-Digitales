-- tb_semaforo.vhd : banco de pruebas del semaforo en la AMIBA 2 (no se agrega a ISE)
-- Un "segundo" dura 100 ciclos de reloj (DIVISOR = 100).
-- Instancia las dos variantes: dut_a (amarillo = LED azul) y dut_m (amarillo = rojo + verde).
-- Comprueba: los seis estados a la mitad de cada intervalo, dos ciclos de 20 s,
-- la pausa con S1 abajo y que con PB1 presionado todos los LED se apagan.
library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity tb_semaforo is
end tb_semaforo;

architecture sim of tb_semaforo is
    constant T   : time := 20 ns;                 -- 50 MHz
    constant SEG : time := 100 * T;               -- un "segundo" acelerado
    signal clk   : std_logic := '0';
    signal pb1   : std_logic := '1';              -- empieza en reinicio
    signal s1    : std_logic := '1';              -- arriba = corre
    signal fin   : boolean := false;
    signal r_a, g_a, b_a : std_logic_vector(0 to 7);
    signal r_m, g_m, b_m : std_logic_vector(0 to 7);
    signal estado_esperado : integer := 0;        -- para ver en la onda
begin
    clk <= not clk after T / 2 when not fin;

    dut_a: entity work.amiba2_semaforo_top
        generic map (DIVISOR => 100, AMARILLO_MEZCLA => false)
        port map (CLK50 => clk, BTN_RST => pb1, SW_RUN => s1, LED_R => r_a, LED_G => g_a, LED_B => b_a);
    dut_m: entity work.amiba2_semaforo_top
        generic map (DIVISOR => 100, AMARILLO_MEZCLA => true)
        port map (CLK50 => clk, BTN_RST => pb1, SW_RUN => s1, LED_R => r_m, LED_G => g_m, LED_B => b_m);

    process
        variable errores : integer := 0;
        type color_t is (R, V, A);                -- rojo, verde, amarillo
        type tres_t is array (0 to 2) of color_t;
        type tabla_t is array (1 to 6) of tres_t;
        -- colores de D1, D2, D3 en cada estado (tabla G.2)
        constant TABLA : tabla_t := ((R, R, V), (R, R, A), (R, V, R), (R, A, R), (V, R, R), (A, R, R));
        constant MITAD : time := SEG / 2;

        procedure revisar(c : boolean; m : string) is
        begin
            if not c then
                report "ERROR: " & m severity error;
                errores := errores + 1;
            end if;
        end procedure;

        -- revisa los ocho LED de las dos variantes contra el estado e (0 = todo apagado)
        procedure revisar_estado(e : integer; m : string) is
            variable er, eg, eb, mr, mg : std_logic_vector(0 to 7);
        begin
            er := (others => '0'); eg := (others => '0'); eb := (others => '0');
            mr := (others => '0'); mg := (others => '0');
            if e > 0 then
                for k in 0 to 2 loop
                    case TABLA(e)(k) is
                        when R => er(k) := '1'; mr(k) := '1';
                        when V => eg(k) := '1'; mg(k) := '1';
                        when A => eb(k) := '1'; mr(k) := '1'; mg(k) := '1';
                    end case;
                end loop;
            end if;
            revisar(r_a = er and g_a = eg and b_a = eb, m & ": LED de la variante azul");
            revisar(r_m = mr and g_m = mg and b_m = "00000000", m & ": LED de la variante mezcla");
        end procedure;

        -- mitades de los intervalos de la tabla G.2 (en segundos x 2)
        type mitades_t is array (1 to 6) of integer;
        constant MED : mitades_t := (4, 10, 17, 24, 31, 38);   -- 2, 5, 8.5, 12, 15.5, 19 s
        variable t0 : time;
    begin
        -- 1) reinicio con PB1: todo apagado
        wait for 10 * T;
        revisar_estado(0, "PB1 presionado");
        report "PB1 presionado: todos los LED apagados";

        -- 2) dos ciclos completos de 20 s
        wait until rising_edge(clk);
        pb1 <= '0'; t0 := now;
        for ciclo in 0 to 1 loop
            for e in 1 to 6 loop
                wait for t0 + (20 * ciclo) * SEG + MED(e) * MITAD - now;
                estado_esperado <= e;
                revisar_estado(e, "ciclo " & integer'image(ciclo + 1) & ", estado" & integer'image(e));
                report "ciclo " & integer'image(ciclo + 1) & ": estado" & integer'image(e) & " correcto";
            end loop;
        end loop;

        -- 3) pausa: reinicio con S1 abajo; se queda en el estado inicial
        pb1 <= '1'; s1 <= '0';
        wait for 10 * T;
        pb1 <= '0';
        for k in 1 to 6 loop
            wait for 5 * SEG;
            estado_esperado <= 1;
            revisar_estado(1, "S1 abajo, " & integer'image(5 * k) & " s");
        end loop;
        report "S1 abajo: 30 s detenido en el estado1";

        -- 4) se sube S1: la secuencia corre otra vez
        wait until rising_edge(clk);
        s1 <= '1'; t0 := now;
        wait for t0 + 4 * SEG + MITAD - now;     -- 4.5 s: estado2 (el divisor no se detuvo: +-1 s)
        estado_esperado <= 2;
        revisar_estado(2, "S1 arriba otra vez");
        report "S1 arriba: la secuencia continua";

        -- 5) PB1 a la mitad de la secuencia: todo apagado
        pb1 <= '1';
        wait for 10 * T;
        estado_esperado <= 0;
        revisar_estado(0, "PB1 durante la secuencia");

        if errores = 0 then
            report "SEMAFORO OK: 6 estados, ciclo de 20 s, pausa con S1, reinicio con PB1, dos variantes de color";
        else
            report "SEMAFORO: HAY " & integer'image(errores) & " ERRORES" severity error;
        end if;
        fin <= true;
        wait;
    end process;
end sim;
