-- hdmi_cfg.vhd : configura el transmisor HDMI (ADV7513) por I2C.
-- Direccion de escritura 0x72. Entrada: RGB 4:4:4 de 8 bits con DE y
-- sincronias separadas. Modo DVI (reg 0xAF = 0x04): no requiere InfoFrames.
-- Para HDMI con InfoFrames usar 0xAF = 0x06.
-- Secuencia atribuida a Analog Devices y usada en proyectos para
-- ADV7513; fuente exacta sin identificar. Los registros 0x98, 0x9A,
-- 0x9C, 0x9D, 0xA2, 0xA3 y 0xE0 coinciden con la guia de
-- programacion del ADV7513 (sec. 4.2.9). Probada en la tarjeta C5G.
library ieee;
use ieee.std_logic_1164.all;

entity hdmi_cfg is
  port (
    clk     : in    std_logic;
    rst_n   : in    std_logic;
    scl     : out   std_logic;
    sda     : inout std_logic;
    done    : out   std_logic;
    ack_err : out   std_logic
  );
end entity;

architecture rtl of hdmi_cfg is
  constant N : integer := 41;
  type tbl_t is array (0 to N-1) of std_logic_vector(15 downto 0);
  constant TBL : tbl_t := (
    x"9803",  -- requerido por ADI
    x"D6C0",  -- HPD siempre en alto
    x"4110",  -- encender el transmisor (sin power-down)
    x"9A70",  -- requerido por ADI
    x"9C30",  -- requerido por ADI
    x"9D61",  -- reloj de entrada sin dividir
    x"A2A4",  -- requerido por ADI
    x"A3A4",  -- requerido por ADI
    x"E0D0",  -- requerido por ADI
    x"1500",  -- Input ID 0: RGB 4:4:4 con sincronias separadas
    x"1638",  -- salida 4:4:4, 8 bits, estilo 1, flanco de subida
    x"1700",  -- relacion de aspecto 4:3, polaridad de sincronia sin cambio
    x"1800",  -- conversion de color (CSC) apagada
    x"3B00",  -- repeticion de pixel: automatica
    x"4000",  -- paquete de control general
    x"4808",  -- orden de bus normal, datos justificados a la derecha
    x"49A8",  -- requerido por ADI
    x"4C00",  -- requerido por ADI
    x"5510",  -- AVI InfoFrame: RGB 4:4:4
    x"5708",  -- AVI InfoFrame: rango de cuantizacion
    x"7301",
    x"9480",  -- interrupcion HPD habilitada
    x"9902",  -- requerido por ADI
    x"9B18",  -- requerido por ADI
    x"9F00",  -- requerido por ADI
    x"A100",  -- monitor sense: power-down desactivado
    x"A408",  -- requerido por ADI
    x"A504",  -- requerido por ADI
    x"A600",  -- requerido por ADI
    x"A700",  -- requerido por ADI
    x"A800",  -- requerido por ADI
    x"A900",  -- requerido por ADI
    x"AA00",  -- requerido por ADI
    x"AB40",  -- requerido por ADI
    x"AF04",  -- HDCP apagado, modo DVI
    x"B900",  -- requerido por ADI
    x"BA60",  -- retardo del reloj de entrada: ninguno
    x"BB00",  -- requerido por ADI
    x"DE9C",  -- requerido por ADI
    x"E460",  -- requerido por ADI
    x"FA7D"   -- intentos de busqueda de fase (audio)
  );

  type state_t is (S_PWR, S_GO, S_B1, S_B0, S_GAP, S_DONE);
  signal state : state_t := S_PWR;
  signal idx   : integer range 0 to N-1 := 0;
  signal wcnt  : integer range 0 to 2000000 := 0;
  signal start : std_logic := '0';
  signal word  : std_logic_vector(15 downto 0) := (others => '0');
  signal busy  : std_logic;
begin
  u_i2c : entity work.i2c_wr
    port map (clk => clk, rst_n => rst_n, start => start,
              dev_addr => x"72", word => word,
              busy => busy, ack_err => ack_err, scl => scl, sda => sda);

  done <= '1' when state = S_DONE else '0';

  process(clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        state <= S_PWR; idx <= 0; wcnt <= 0; start <= '0';
      else
        case state is
          when S_PWR =>                        -- esperar 20 ms tras el encendido
            if wcnt = 1000000 then
              wcnt <= 0; idx <= 0; state <= S_GO;
            else
              wcnt <= wcnt + 1;
            end if;
          when S_GO =>
            word  <= TBL(idx);
            start <= '1';
            state <= S_B1;
          when S_B1 =>
            start <= '0';
            if busy = '1' then state <= S_B0; end if;
          when S_B0 =>
            if busy = '0' then wcnt <= 0; state <= S_GAP; end if;
          when S_GAP =>                        -- pausa de 100 us entre escrituras
            if wcnt = 5000 then
              wcnt <= 0;
              if idx = N-1 then
                state <= S_DONE;
              else
                idx <= idx + 1; state <= S_GO;
              end if;
            else
              wcnt <= wcnt + 1;
            end if;
          when S_DONE =>
            null;
        end case;
      end if;
    end if;
  end process;
end architecture;
