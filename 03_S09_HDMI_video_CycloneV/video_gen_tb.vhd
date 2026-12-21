-- video_gen_tb.vhd : banco de pruebas del generador de video 640x480 (sesion 9).
-- Simula un cuadro completo (800 x 525 = 420 000 pixeles a 25 MHz) y cuenta,
-- en pixeles, cuanto tiempo estan activas HS, VS y DE. Tambien revisa el
-- periodo de HS, el ancho del pulso y el color de las ocho barras en la linea 0.
library ieee;
use ieee.std_logic_1164.all;

entity video_gen_tb is
end entity;

architecture sim of video_gen_tb is
  constant T : time := 20 ns;                 -- CLOCK_50
  signal clk   : std_logic := '0';
  signal rst_n : std_logic := '0';
  signal en    : std_logic := '0';            -- habilitacion de pixel (25 MHz)
  signal sw    : std_logic_vector(9 downto 0) := (others => '0');   -- patron 000: barras
  signal key   : std_logic_vector(3 downto 1) := (others => '1');
  signal hs, vs, de : std_logic;
  signal rgb   : std_logic_vector(23 downto 0);
  signal fin   : boolean := false;
  -- contadores visibles en la forma de onda
  signal n_pix, n_de, n_hs, n_vs : integer := 0;
begin
  clk <= not clk after T / 2 when not fin else '0';

  process(clk)                                -- igual que en hdmi_pattern: en = t
  begin
    if rising_edge(clk) then en <= not en; end if;
  end process;

  dut : entity work.video_gen
    port map (clk => clk, rst_n => rst_n, en => en, sw => sw, key => key,
              hs => hs, vs => vs, de => de, rgb => rgb);

  principal : process
    type colores_t is array (0 to 7) of std_logic_vector(23 downto 0);
    constant BARRAS : colores_t := (x"FFFFFF", x"FFFF00", x"00FFFF", x"00FF00",
                                    x"FF00FF", x"FF0000", x"0000FF", x"000000");
    variable errores : integer := 0;
    variable cde, chs, cvs : integer := 0;
    variable col : integer := -1;             -- columna dentro de la primera linea
    variable hs_ant : std_logic := '1';
    variable ult_baja, periodo, ancho : integer := -1;
    procedure revisar(cond : boolean; msg : string) is
    begin
      if not cond then report msg severity error; errores := errores + 1; end if;
    end procedure;
  begin
    rst_n <= '0';
    wait for 200 ns;
    wait until rising_edge(clk) and en = '1';
    rst_n <= '1';
    for k in 0 to 420000 - 1 loop             -- exactamente un cuadro
      wait until rising_edge(clk) and en = '1';
      wait for 1 ns;                          -- leer salidas ya actualizadas
      if de = '1' then cde := cde + 1; end if;
      if hs = '0' then chs := chs + 1; end if;
      if vs = '0' then cvs := cvs + 1; end if;
      -- periodo y ancho de HS
      if hs = '0' and hs_ant = '1' then
        if ult_baja >= 0 and periodo < 0 then periodo := k - ult_baja; end if;
        ult_baja := k;
      elsif hs = '1' and hs_ant = '0' and ancho < 0 then
        ancho := k - ult_baja;
      end if;
      hs_ant := hs;
      -- colores de la primera linea: tomar el centro de cada barra
      if k < 800 and de = '1' then
        col := col + 1;
        if (col mod 80) = 40 then
          revisar(rgb = BARRAS(col / 80), "barra " & integer'image(col / 80) & " con color incorrecto");
        end if;
      end if;
      n_pix <= k + 1; n_de <= cde; n_hs <= chs; n_vs <= cvs;
    end loop;
    report "DE activo: " & integer'image(cde) & " pixeles (esperado 307200 = 640 x 480)";
    report "HS en bajo: " & integer'image(chs) & " (esperado 50400 = 96 x 525)";
    report "VS en bajo: " & integer'image(cvs) & " (esperado 1600 = 2 lineas x 800)";
    report "Periodo de HS: " & integer'image(periodo) & " pixeles, pulso de " & integer'image(ancho);
    revisar(cde = 307200, "numero de pixeles visibles incorrecto");
    revisar(chs = 50400, "tiempo de HS incorrecto");
    revisar(cvs = 1600, "tiempo de VS incorrecto");
    revisar(periodo = 800, "periodo de linea incorrecto");
    revisar(ancho = 96, "ancho del pulso HS incorrecto");
    revisar(col = 639, "la primera linea no tiene 640 pixeles visibles");
    if errores = 0 then
      report "video_gen_tb: TODO CORRECTO" severity note;
    else
      report "video_gen_tb: HAY " & integer'image(errores) & " ERRORES" severity error;
    end if;
    fin <= true;
    wait;
  end process;
end architecture;
