-- ==========================================================================
--  lcd_hd44780.vhd
--  Controlador de la pantalla LCD de 2x16 (HD44780 o compatible) conectada
--  al puerto de expansión P5 de la AMIBA 7, interfaz de 8 bits.
--
--  Se comporta como un periférico externo de la computadora:
--    * al salir del reset ejecuta la secuencia de inicialización
--      (8 bits, 2 líneas, display encendido sin cursor, borrar, incremento)
--    * cada escritura del CPU (comando o dato) genera el pulso E y espera el
--      tiempo de ejecución de la instrucción del LCD (50 us, o 2 ms para
--      "borrar" y "regresar al inicio")
--    * 'ocupado' = '1' mientras inicializa o ejecuta; el programa debe
--      esperar a que valga '0' antes de escribir (bit 7 de $1010, como la
--      bandera BF del HD44780).  Las escrituras con ocupado = '1' se ignoran.
--  RW se mantiene en '0' (sólo escritura): el LCD nunca maneja el bus, así
--  que no se aplican 5 V a las terminales del FPGA.
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity lcd_hd44780 is
  generic (
    CLK_HZ : integer := 50000000
  );
  port (
    clk     : in  std_logic;
    rst     : in  std_logic;
    wr_cmd  : in  std_logic;                     -- pulso: escribir comando
    wr_dat  : in  std_logic;                     -- pulso: escribir dato (carácter)
    din     : in  std_logic_vector(7 downto 0);
    ocupado : out std_logic;
    lcd_rs  : out std_logic;
    lcd_rw  : out std_logic;
    lcd_e   : out std_logic;
    lcd_d   : out std_logic_vector(7 downto 0)
  );
end entity;

architecture rtl of lcd_hd44780 is
  constant CICLOS_US : integer := (CLK_HZ + 999999) / 1000000;
  constant T_ARRANQUE : integer := 40000 * CICLOS_US;   -- 40 ms después de encender
  constant T_1US      : integer := CICLOS_US;
  constant T_CORTO    : integer := 50 * CICLOS_US;      -- instrucción normal
  constant T_LARGO    : integer := 2000 * CICLOS_US;    -- borrar / inicio

  type t_estado is (ARRANQUE, INICIA, REPOSO, PREPARA, PULSO_E, EJECUTA);
  signal estado : t_estado := ARRANQUE;
  signal cuenta : integer range 0 to T_ARRANQUE := 0;
  signal espera : integer range 0 to T_ARRANQUE := 0;

  -- secuencia de inicialización: (comando, tiempo de espera en us)
  type t_ini is array (0 to 6) of std_logic_vector(7 downto 0);
  type t_tie is array (0 to 6) of integer;
  constant INI_CMD : t_ini := (x"38", x"38", x"38", x"38", x"0C", x"01", x"06");
  constant INI_US  : t_tie := (5000,  200,   50,    50,    50,    2000,  50);
  signal indice  : integer range 0 to 7 := 0;
  signal en_ini  : std_logic := '1';

  signal rs_r, e_r : std_logic := '0';
  signal d_r       : std_logic_vector(7 downto 0) := (others => '0');
begin
  process (clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        estado <= ARRANQUE;
        cuenta <= 0;
        indice <= 0;
        en_ini <= '1';
        e_r    <= '0';
      else
        case estado is
          when ARRANQUE =>                         -- espera a que el LCD encienda
            if cuenta = T_ARRANQUE - 1 then
              cuenta <= 0;
              estado <= INICIA;
            else
              cuenta <= cuenta + 1;
            end if;

          when INICIA =>                           -- siguiente comando de inicio
            if indice = 7 then
              en_ini <= '0';
              estado <= REPOSO;
            else
              rs_r   <= '0';
              d_r    <= INI_CMD(indice);
              espera <= INI_US(indice) * CICLOS_US;
              indice <= indice + 1;
              cuenta <= 0;
              estado <= PREPARA;
            end if;

          when REPOSO =>
            if wr_cmd = '1' or wr_dat = '1' then
              rs_r <= wr_dat;
              d_r  <= din;
              if wr_cmd = '1' and din(7 downto 2) = "000000" then
                espera <= T_LARGO;                 -- $01 borrar, $02/$03 inicio
              else
                espera <= T_CORTO;
              end if;
              cuenta <= 0;
              estado <= PREPARA;
            end if;

          when PREPARA =>                          -- RS y datos estables (tAS)
            if cuenta = T_1US - 1 then
              cuenta <= 0;
              e_r    <= '1';
              estado <= PULSO_E;
            else
              cuenta <= cuenta + 1;
            end if;

          when PULSO_E =>                          -- ancho del pulso E
            if cuenta = T_1US - 1 then
              cuenta <= 0;
              e_r    <= '0';                       -- el LCD toma el dato aquí
              estado <= EJECUTA;
            else
              cuenta <= cuenta + 1;
            end if;

          when EJECUTA =>                          -- tiempo de ejecución del LCD
            if cuenta >= espera - 1 then
              cuenta <= 0;
              if en_ini = '1' then
                estado <= INICIA;
              else
                estado <= REPOSO;
              end if;
            else
              cuenta <= cuenta + 1;
            end if;
        end case;
      end if;
    end if;
  end process;

  ocupado <= '0' when estado = REPOSO else '1';
  lcd_rs  <= rs_r;
  lcd_rw  <= '0';
  lcd_e   <= e_r;
  lcd_d   <= d_r;
end architecture;
