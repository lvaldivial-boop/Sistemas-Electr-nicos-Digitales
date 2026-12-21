-- nucleo.vhd (practica W) : computadora de 8 bits con microprocesador 6502
-- dentro del FPGA (sbc65). Equivale a armar en protoboard un 65C02 con su
-- RAM, ROM, una VIA 65C22 y una ACIA 65C51, pero con el mapa de memoria de
-- la tarjeta W65C816SXB, para que el mismo programa corra en las dos.
--
-- Mapa de memoria:
--   $0000-$3FFF  RAM de 16 KB (pagina cero, pila en $0100, variables)
--   $7F80-$7F83  ACIA compatible con 65C51: datos, estado, comando, control
--                (velocidad fija de 115200 8N1; el registro de control se
--                guarda pero no cambia la velocidad). Recepcion con cola de
--                64 bytes y transmision con cola de 32 (bit 4 = hay lugar)
--   $7FC0-$7FCF  VIA compatible con 65C22 (puertos y temporizador T1):
--                $7FC0 ORB, $7FC1 ORA, $7FC2 DDRB, $7FC3 DDRA
--                $7FC4/5 T1C-L/H, $7FC6/7 T1L-L/H, $7FCB ACR (bit 6 = T1
--                continuo), $7FCD IFR (bit 6 = T1), $7FCE IER
--                puerto B -> led;  puerto A <- sw (bits con DDRA = 0)
--                T1 cuenta ciclos del procesador y pide IRQ si IER(6) = 1.
--                Periodo en modo continuo: N + 1 ciclos (en el W65C22 real,
--                N + 2). No hay T2, registro de corrimiento ni CA/CB.
--   $E000-$FFFF  ROM de 8 KB con el programa (rom65_contenido.vhd, generado
--                por asm65.py) y los vectores en $FFFA-$FFFF
--
-- El nucleo del procesador NO se incluye: se usa el 6502 en Verilog de
-- Arlet Ottens (github.com/Arlet/verilog-6502, archivos cpu.v y ALU.v), que
-- se agrega al proyecto junto con este archivo (proyecto mixto VHDL/Verilog).
-- Ese nucleo lee la memoria de forma sincrona (el dato llega un ciclo despues
-- de la direccion) y tiene una entrada RDY que aqui se usa como habilitacion
-- de reloj para correr a CPU_HZ (10 MHz; con 1 MHz, como el cristal de la
-- propuesta, hola.s funciona pero el monitor no alcanza a recibir programas
-- pegados a 115200 baudios).
--
-- Controles:
--   aux  alterna CORRIDA / PASO A PASO
--   paso en PASO A PASO ejecuta un ciclo de bus
-- Indicadores:
--   CORRIDA     hex = ultimo caracter recibido & puerto B, led = puerto B,
--               alarma = hay un caracter sin leer en la ACIA
--   PASO A PASO hex = bus de direcciones, led = bus de datos, alarma = escritura
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lcd_texto_pkg.all;
use work.mem_pkg.all;
use work.rom65_contenido_pkg.all;

entity nucleo is
  generic (CLK_HZ : natural := 50_000_000;
           CPU_HZ : natural := 10_000_000);
  port (clk     : in  std_logic;
        rst     : in  std_logic;
        sw      : in  std_logic_vector(7 downto 0);
        paso    : in  std_logic;
        aux     : in  std_logic;
        uart_rx : in  std_logic;
        uart_tx : out std_logic;
        led     : out std_logic_vector(7 downto 0);
        hex     : out std_logic_vector(15 downto 0);
        alarma  : out std_logic;
        lcd1    : out std_logic_vector(127 downto 0);   -- texto del LCD 16x2, linea 1
        lcd2    : out std_logic_vector(127 downto 0));  -- linea 2
end entity;

architecture rtl of nucleo is
  component cpu                                   -- cpu.v de Arlet Ottens
    port (clk   : in  std_logic;
          reset : in  std_logic;
          AB    : out std_logic_vector(15 downto 0);
          DI    : in  std_logic_vector(7 downto 0);
          DO    : out std_logic_vector(7 downto 0);
          WE    : out std_logic;
          IRQ   : in  std_logic;
          NMI   : in  std_logic;
          RDY   : in  std_logic);
  end component;

  constant DIV : natural := CLK_HZ / CPU_HZ;
  signal div_cnt : natural range 0 to DIV := 0;
  signal ena     : std_logic;
  signal pasoapaso : std_logic := '0';
  signal aux_p, paso_p : std_logic;
  signal rst_n   : std_logic;
  signal cero    : std_logic;

  signal ab      : std_logic_vector(15 downto 0);
  signal di, do_cpu : std_logic_vector(7 downto 0);
  signal we      : std_logic;
  signal bus_dat : std_logic_vector(7 downto 0);
  signal ab_ant  : std_logic_vector(15 downto 0) := (others => '0');
  signal we_ant  : std_logic := '0';
  signal do_ant  : std_logic_vector(7 downto 0) := (others => '0');

  signal ram     : byte_array(0 to 16383) := (others => x"00");
  signal ram_q, rom_q : std_logic_vector(7 downto 0) := (others => '0');
  type sel_t is (S_RAM, S_ROM, S_ES, S_NADA);
  signal sel_q   : sel_t := S_NADA;
  signal es_q    : std_logic_vector(7 downto 0) := (others => '0');

  -- VIA
  signal orb, ora, ddrb, ddra : std_logic_vector(7 downto 0) := (others => '0');
  signal t1_cnt, t1_lat : unsigned(15 downto 0) := (others => '1');
  signal t1_arm  : std_logic := '0';      -- en un disparo: aun no llega a 0
  signal acr     : std_logic_vector(7 downto 0) := (others => '0');
  signal ifr6, ier6 : std_logic := '0';
  signal via_irq : std_logic;
  -- ACIA
  signal rx_dat  : std_logic_vector(7 downto 0);
  signal rx_ok   : std_logic;
  -- cola de recepcion de 64 bytes (el 65C51 real solo tiene 1 byte; la cola
  -- permite pegar programas en el monitor sin perder caracteres)
  type cola_t is array (0 to 63) of std_logic_vector(7 downto 0);
  signal rxf     : cola_t;
  signal rx_wp, rx_rp : unsigned(5 downto 0) := (others => '0');
  signal rx_n    : unsigned(6 downto 0) := (others => '0');
  signal rx_cab  : std_logic_vector(7 downto 0);         -- byte mas antiguo
  signal rx_ult  : std_logic_vector(7 downto 0) := (others => '0');  -- ultimo recibido (LCD)
  signal rx_pop  : std_logic;
  signal rdrf    : std_logic;
  signal ovr     : std_logic := '0';
  signal cmd_r, ctl_r : std_logic_vector(7 downto 0) := (others => '0');
  signal tx_wr   : std_logic := '0';
  signal tx_dat  : std_logic_vector(7 downto 0) := (others => '0');
  signal llena   : std_logic;
begin
  rst_n <= not rst;
  cero  <= '0';

  -- Habilitacion de reloj del procesador
  u_fa : entity work.flanco port map (clk => clk, x => aux,  p => aux_p);
  u_fp : entity work.flanco port map (clk => clk, x => paso, p => paso_p);
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then pasoapaso <= '0';
      elsif aux_p = '1' then pasoapaso <= not pasoapaso;
      end if;
      if div_cnt = DIV - 1 then div_cnt <= 0; else div_cnt <= div_cnt + 1; end if;
    end if;
  end process;
  ena <= paso_p when pasoapaso = '1' else
         '1' when div_cnt = 0 else '0';

  u_cpu : cpu
    port map (clk => clk, reset => rst, AB => ab, DI => di, DO => do_cpu,
              WE => we, IRQ => via_irq, NMI => cero, RDY => ena);
  via_irq <= ifr6 and ier6;

  -- Memorias y E/S. El nucleo de Arlet espera memoria SINCRONA respecto a SU
  -- reloj: el dato de la direccion AB del ciclo n llega por DI en el ciclo
  -- n+1. Como su reloj efectivo es clk con RDY = ena, la memoria solo registra
  -- la direccion en los flancos habilitados (ena = 1). Si registrara en cada
  -- flanco de clk, DI tendria el dato de la direccion NUEVA y el procesador
  -- leeria todo corrido un ciclo (no arranca).
  process(clk)
    variable d : natural range 0 to 65535;
  begin
    if rising_edge(clk) then
      d := to_integer(unsigned(ab));
      if ena = '1' then
        ram_q <= ram(d mod 16384);
        rom_q <= ROM65(d mod 8192);
        if ab(15 downto 14) = "00" then sel_q <= S_RAM;
        elsif ab(15 downto 13) = "111" then sel_q <= S_ROM;
        elsif ab(15 downto 8) = x"7F" then sel_q <= S_ES;
        else sel_q <= S_NADA; end if;

        -- lectura de los registros de E/S
        case ab is
          when x"7F80" => es_q <= rx_cab;
          when x"7F81" => es_q <= "000" & (not llena) & rdrf & ovr & "00";
          when x"7F82" => es_q <= cmd_r;
          when x"7F83" => es_q <= ctl_r;
          when x"7FC0" => es_q <= orb;
          when x"7FC1" => es_q <= (ora and ddra) or (sw and not ddra);
          when x"7FC2" => es_q <= ddrb;
          when x"7FC3" => es_q <= ddra;
          when x"7FC4" => es_q <= std_logic_vector(t1_cnt(7 downto 0));
          when x"7FC5" => es_q <= std_logic_vector(t1_cnt(15 downto 8));
          when x"7FC6" => es_q <= std_logic_vector(t1_lat(7 downto 0));
          when x"7FC7" => es_q <= std_logic_vector(t1_lat(15 downto 8));
          when x"7FCB" => es_q <= acr;
          when x"7FCD" => es_q <= (ifr6 and ier6) & ifr6 & "000000";
          when x"7FCE" => es_q <= '1' & ier6 & "000000";
          when others  => es_q <= x"FF";
        end case;

        -- ciclo de bus que se completa (para el modo paso a paso)
        ab_ant <= ab; we_ant <= we; do_ant <= do_cpu;
      end if;

      -- escrituras (solo en el ciclo habilitado)
      tx_wr <= '0';
      if rst = '1' then
        orb <= x"00"; ora <= x"00"; ddrb <= x"00"; ddra <= x"00";
        ovr <= '0'; cmd_r <= x"00"; ctl_r <= x"00";
        acr <= x"00"; ifr6 <= '0'; ier6 <= '0'; t1_arm <= '0';
      else
        if rx_ok = '1' and rx_n = 64 then
          ovr <= '1';                                       -- cola llena: se pierde
        end if;
        if ena = '1' then
          -- temporizador T1: cuenta un ciclo del procesador
          if t1_cnt = 0 then
            if t1_arm = '1' then
              ifr6 <= '1';
              if acr(6) = '0' then t1_arm <= '0'; end if;
            end if;
            if acr(6) = '1' then t1_cnt <= t1_lat; else t1_cnt <= x"FFFF"; end if;
          else
            t1_cnt <= t1_cnt - 1;
          end if;
          -- acceso del procesador (tiene prioridad sobre el conteo)
          if we = '1' then
            if ab(15 downto 14) = "00" then
              ram(d mod 16384) <= do_cpu;
            end if;
            case ab is
              when x"7F80" => tx_dat <= do_cpu; tx_wr <= '1';
              when x"7F81" => cmd_r <= x"00"; ovr <= '0';      -- reinicio programado
              when x"7F82" => cmd_r <= do_cpu;
              when x"7F83" => ctl_r <= do_cpu;
              when x"7FC0" => orb  <= do_cpu;
              when x"7FC1" => ora  <= do_cpu;
              when x"7FC2" => ddrb <= do_cpu;
              when x"7FC3" => ddra <= do_cpu;
              when x"7FC4" | x"7FC6" => t1_lat(7 downto 0) <= unsigned(do_cpu);
              when x"7FC5" =>                                 -- carga y arranca T1
                t1_lat(15 downto 8) <= unsigned(do_cpu);
                t1_cnt <= unsigned(do_cpu) & t1_lat(7 downto 0);
                ifr6 <= '0'; t1_arm <= '1';
              when x"7FC7" => t1_lat(15 downto 8) <= unsigned(do_cpu); ifr6 <= '0';
              when x"7FCB" => acr <= do_cpu;
              when x"7FCD" => if do_cpu(6) = '1' then ifr6 <= '0'; end if;
              when x"7FCE" => if do_cpu(6) = '1' then ier6 <= do_cpu(7); end if;
              when others  => null;
            end case;
          elsif ab = x"7F80" then
            ovr <= '0';                                     -- leer datos limpia OVR
          elsif ab = x"7FC4" then
            ifr6 <= '0';                                    -- leer T1C-L limpia IFR(6)
          end if;
        end if;
      end if;
    end if;
  end process;

  -- Cola de recepcion: entra cada byte del uart_rx; sale uno cada vez que el
  -- procesador lee el registro de datos ($7F80). RDRF = cola no vacia.
  rx_pop <= '1' when ena = '1' and we = '0' and ab = x"7F80" else '0';
  process(clk)
    variable mete, saca : boolean;
  begin
    if rising_edge(clk) then
      mete := rx_ok = '1' and rx_n /= 64;
      saca := rx_pop = '1' and rx_n /= 0;
      if mete then
        rxf(to_integer(rx_wp)) <= rx_dat;
      end if;
      if rx_ok = '1' then
        rx_ult <= rx_dat;
      end if;
      if rst = '1' then
        rx_wp <= (others => '0'); rx_rp <= (others => '0'); rx_n <= (others => '0');
      else
        if mete then rx_wp <= rx_wp + 1; end if;
        if saca then rx_rp <= rx_rp + 1; end if;
        if mete and not saca then
          rx_n <= rx_n + 1;
        elsif saca and not mete then
          rx_n <= rx_n - 1;
        end if;
      end if;
    end if;
  end process;
  rx_cab <= rxf(to_integer(rx_rp));
  rdrf   <= '0' when rx_n = 0 else '1';

  with sel_q select
    di <= ram_q when S_RAM,
          rom_q when S_ROM,
          es_q  when S_ES,
          x"FF" when others;

  -- UART: la cola de 32 bytes hace las veces del registro de transmision
  u_rx : entity work.uart_rx port map (clk => clk, rst_n => rst_n, rx => uart_rx,
                                       data => rx_dat, valid => rx_ok);
  u_tx : entity work.uart_cola
    port map (clk => clk, rst_n => rst_n, wr => tx_wr, dato => tx_dat,
              llena => llena, vacia => open, tx => uart_tx);

  -- Indicadores
  -- En paso a paso se muestra el ciclo de bus ya completado, como en un
  -- 6502 real: direccion, lectura/escritura y el dato que viajo por el bus.
  hex    <= ab_ant when pasoapaso = '1' else rx_ult & (orb and ddrb);
  bus_dat <= do_ant when we_ant = '1' else di;
  led    <= bus_dat when pasoapaso = '1' else (orb and ddrb);
  alarma <= we_ant when pasoapaso = '1' else rdrf;
  -- Texto para el LCD 16x2
  lcd1 <= pad16(txt("PASO A PASO")) when pasoapaso = '1' else
          pad16(txt("6502 CORRIDA"));
  lcd2 <= pad16(txt("AB=") & hexs(ab_ant) & txt(" W D=") & hexs(bus_dat)) when pasoapaso = '1' and we_ant = '1' else
          pad16(txt("AB=") & hexs(ab_ant) & txt(" R D=") & hexs(bus_dat)) when pasoapaso = '1' else
          pad16(txt("RX=") & ascii(rx_ult) & txt(" ") & hexs(rx_ult) & txt("h PB=") & hexs(orb and ddrb));
end architecture;
