-- memoria_virtual.vhd  (Z.2)
-- Memoria virtual paginada con TLB.
--   Direccion virtual de 12 bits: pagina virtual (11..8) | desplazamiento (7..0)
--   16 paginas virtuales de 256 bytes; memoria fisica de 4 marcos (1 KB);
--   el "disco" guarda las 16 paginas (4 KB) y tarda LAT ciclos en empezar a
--   copiar una pagina, y 256 ciclos mas en copiarla byte por byte.
--   Tabla de paginas: bit de validez y numero de marco por pagina.
--   TLB totalmente asociativa de 2 entradas, reemplazo FIFO.
--   Reemplazo de marcos: FIFO.
-- Solo lecturas (el bit de modificado queda como reto).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity memoria_virtual is
  generic (LAT : positive := 40);
  port (
    clk      : in  std_logic;
    rst      : in  std_logic;
    req      : in  std_logic;
    vaddr    : in  std_logic_vector(11 downto 0);
    ack      : out std_logic;
    data     : out std_logic_vector(7 downto 0);
    tlb_hit  : out std_logic;                      -- pulsos para los contadores
    tlb_miss : out std_logic;
    pf       : out std_logic                       -- fallo de pagina
  );
end entity memoria_virtual;

architecture rtl of memoria_virtual is
  -- contenido del disco: byte(v) = (5*v + 1) mod 256. Se calcula a partir
  -- de la direccion en lugar de guardar 4 KB: para la practica solo importa
  -- cuanto tarda en llegar la pagina.
  function disco(v : unsigned(11 downto 0)) return std_logic_vector is
    variable t : unsigned(14 downto 0);
  begin
    t := resize(v * to_unsigned(5, 3), 15) + 1;
    return std_logic_vector(t(7 downto 0));
  end function;

  type fis_t is array (0 to 1023) of std_logic_vector(7 downto 0);
  signal fisica : fis_t;

  -- tabla de paginas
  signal pt_valido : std_logic_vector(15 downto 0) := (others => '0');
  type marco_t is array (0 to 15) of unsigned(1 downto 0);
  signal pt_marco  : marco_t := (others => (others => '0'));

  -- que pagina hay en cada marco
  type pag_t is array (0 to 3) of unsigned(3 downto 0);
  signal marco_pag    : pag_t := (others => (others => '0'));
  signal marco_usado  : std_logic_vector(3 downto 0) := (others => '0');
  signal ptr_marco    : unsigned(1 downto 0) := (others => '0');

  -- TLB de 2 entradas
  type tlb_vpn_t is array (0 to 1) of unsigned(3 downto 0);
  type tlb_mar_t is array (0 to 1) of unsigned(1 downto 0);
  signal tlb_v   : std_logic_vector(1 downto 0) := (others => '0');
  signal tlb_vpn : tlb_vpn_t := (others => (others => '0'));
  signal tlb_mar : tlb_mar_t := (others => (others => '0'));
  signal ptr_tlb : natural range 0 to 1 := 0;

  type estado_t is (S_IDLE, S_WALK, S_FALLO, S_DISCO, S_COPIA, S_LEE, S_ACK);
  signal estado : estado_t := S_IDLE;

  signal vpn    : unsigned(3 downto 0);
  signal desp   : unsigned(7 downto 0);
  signal paddr  : unsigned(9 downto 0) := (others => '0');
  signal victima: unsigned(1 downto 0) := (others => '0');
  signal cnt    : natural range 0 to LAT := 0;
  signal j      : unsigned(7 downto 0) := (others => '0');
begin
  vpn  <= unsigned(vaddr(11 downto 8));
  desp <= unsigned(vaddr(7 downto 0));

  process (clk)
    variable encontrado : boolean;
    variable marco      : unsigned(1 downto 0);
  begin
    if rising_edge(clk) then
      ack <= '0'; tlb_hit <= '0'; tlb_miss <= '0'; pf <= '0';
      if rst = '1' then
        pt_valido   <= (others => '0');
        marco_usado <= (others => '0');
        tlb_v       <= (others => '0');
        ptr_marco   <= (others => '0');
        ptr_tlb     <= 0;
        estado      <= S_IDLE;
      else
        case estado is
          when S_IDLE =>                         -- 1) buscar en la TLB
            if req = '1' then
              encontrado := false;
              marco := (others => '0');
              for k in 0 to 1 loop
                if tlb_v(k) = '1' and tlb_vpn(k) = vpn then
                  encontrado := true;
                  marco := tlb_mar(k);
                end if;
              end loop;
              if encontrado then
                tlb_hit <= '1';
                paddr   <= marco & desp;
                estado  <= S_LEE;
              else
                tlb_miss <= '1';
                estado   <= S_WALK;
              end if;
            end if;

          when S_WALK =>                         -- 2) leer la tabla de paginas
            if pt_valido(to_integer(vpn)) = '1' then
              marco := pt_marco(to_integer(vpn));
              tlb_v(ptr_tlb)   <= '1';           -- llenar la TLB (FIFO)
              tlb_vpn(ptr_tlb) <= vpn;
              tlb_mar(ptr_tlb) <= marco;
              ptr_tlb <= 1 - ptr_tlb;
              paddr   <= marco & desp;
              estado  <= S_LEE;
            else
              pf     <= '1';
              estado <= S_FALLO;
            end if;

          when S_FALLO =>                        -- 3) liberar el marco victima
            victima <= ptr_marco;
            if marco_usado(to_integer(ptr_marco)) = '1' then
              pt_valido(to_integer(marco_pag(to_integer(ptr_marco)))) <= '0';
              for k in 0 to 1 loop               -- la TLB no debe quedar vieja
                if tlb_vpn(k) = marco_pag(to_integer(ptr_marco)) then
                  tlb_v(k) <= '0';
                end if;
              end loop;
            end if;
            cnt    <= LAT;
            estado <= S_DISCO;

          when S_DISCO =>                        -- 4) latencia del disco
            if cnt = 0 then
              j      <= (others => '0');
              estado <= S_COPIA;
            else
              cnt <= cnt - 1;
            end if;

          when S_COPIA =>                        -- 5) copiar 256 bytes
            fisica(to_integer(victima & j)) <= disco(vpn & j);
            if j = 255 then
              pt_valido(to_integer(vpn)) <= '1';
              pt_marco(to_integer(vpn))  <= victima;
              marco_pag(to_integer(victima))   <= vpn;
              marco_usado(to_integer(victima)) <= '1';
              ptr_marco <= ptr_marco + 1;
              estado    <= S_WALK;               -- reintentar: ahora si esta
            else
              j <= j + 1;
            end if;

          when S_LEE =>                          -- 6) leer la memoria fisica
            data   <= fisica(to_integer(paddr));
            ack    <= '1';
            estado <= S_ACK;

          when S_ACK =>
            estado <= S_IDLE;
        end case;
      end if;
    end if;
  end process;
end architecture rtl;
