-- sram_test.vhd : top-level. Prueba de la SRAM externa de 4 Mb (256K x 16).
-- KEY[0] reset (activo en bajo).
-- SW[9] = 0 : PRUEBA AUTOMATICA. KEY[1] escribe las 262144 posiciones con un patron
--             y luego las lee y compara. SW[1:0] elige el patron:
--             00 direccion, 01 direccion negada, 10 alterna 5555/AAAA, 11 pseudoaleatorio.
--             SW[8] = 1 inyecta una falla (invierte el bit 0 al escribir la posicion 0x12345).
--             LEDG0 = ejecutando, LEDG1 = PASS, LEDG2 = FAIL. LEDR = numero de errores (satura en 1023).
-- SW[9] = 1 : MODO MANUAL. Direccion = SW[3:0]. Dato = "101010" & SW[8:4] & not SW[8:4].
--             KEY[2] escribe, KEY[3] lee. LEDR muestra los 10 bits bajos del dato leido.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sram_test is
  port (
    CLOCK_50  : in    std_logic;
    KEY       : in    std_logic_vector(3 downto 0);
    SW        : in    std_logic_vector(9 downto 0);
    LEDR      : out   std_logic_vector(9 downto 0);
    LEDG      : out   std_logic_vector(2 downto 0);
    SRAM_A    : out   std_logic_vector(17 downto 0);
    SRAM_D    : inout std_logic_vector(15 downto 0);
    SRAM_CE_N : out   std_logic;
    SRAM_OE_N : out   std_logic;
    SRAM_WE_N : out   std_logic;
    SRAM_LB_N : out   std_logic;
    SRAM_UB_N : out   std_logic
  );
end entity;

architecture rtl of sram_test is
  constant SEED      : std_logic_vector(15 downto 0) := x"ACE1";
  constant LAST      : std_logic_vector(17 downto 0) := (others => '1');
  constant FAULT_ADR : std_logic_vector(17 downto 0) := "01" & x"2345";

  type state_t is (S_IDLE, S_WR, S_WRW, S_RD, S_RDW, S_FIN, S_MW, S_MR);
  signal state : state_t := S_IDLE;

  signal k1, k2   : std_logic_vector(3 downto 0) := (others => '1');
  signal k3       : std_logic_vector(3 downto 0) := (others => '1');
  signal pressed  : std_logic_vector(3 downto 0);
  signal rst_n    : std_logic;

  signal req, we  : std_logic := '0';
  signal c_addr   : std_logic_vector(17 downto 0) := (others => '0');
  signal c_wdata  : std_logic_vector(15 downto 0) := (others => '0');
  signal c_rdata  : std_logic_vector(15 downto 0);
  signal c_done   : std_logic;
  signal c_busy   : std_logic;

  signal addr     : std_logic_vector(17 downto 0) := (others => '0');
  signal lfsr     : std_logic_vector(15 downto 0) := SEED;
  signal errs     : unsigned(9 downto 0) := (others => '0');
  signal run_l, pass_l, fail_l : std_logic := '0';
  signal rd_hold  : std_logic_vector(9 downto 0) := (others => '0');

  function pat(sel : std_logic_vector(1 downto 0);
               a   : std_logic_vector(17 downto 0);
               l   : std_logic_vector(15 downto 0)) return std_logic_vector is
    variable d : std_logic_vector(15 downto 0);
  begin
    case sel is
      when "00" =>
        d := a(15 downto 0);
        d(15 downto 14) := a(15 downto 14) xor a(17 downto 16);
        return d;
      when "01" =>
        d := not a(15 downto 0);
        d(15 downto 14) := not (a(15 downto 14) xor a(17 downto 16));
        return d;
      when "10" =>
        if a(0) = '0' then return x"5555"; else return x"AAAA"; end if;
      when others =>
        return l;
    end case;
  end function;

  function nxt(l : std_logic_vector(15 downto 0)) return std_logic_vector is
  begin
    return l(14 downto 0) & (l(15) xor l(13) xor l(12) xor l(10));
  end function;
begin
  rst_n   <= k2(0);
  pressed <= k3 and not k2;   -- flanco de bajada = boton presionado (activo en bajo)

  u_ctrl : entity work.sram_ctrl
    port map (clk => CLOCK_50, rst_n => rst_n, req => req, we => we,
              addr => c_addr, wdata => c_wdata, rdata => c_rdata,
              done => c_done, busy => c_busy,
              sram_a => SRAM_A, sram_d => SRAM_D, sram_ce_n => SRAM_CE_N,
              sram_oe_n => SRAM_OE_N, sram_we_n => SRAM_WE_N,
              sram_lb_n => SRAM_LB_N, sram_ub_n => SRAM_UB_N);

  LEDG <= fail_l & pass_l & run_l;
  LEDR <= std_logic_vector(errs) when SW(9) = '0' else rd_hold;

  process (CLOCK_50)
    variable w : std_logic_vector(15 downto 0);
  begin
    if rising_edge(CLOCK_50) then
      -- sincronizador de botones (dos etapas) y registro para detectar el flanco
      k1 <= KEY;
      k2 <= k1;
      k3 <= k2;
      req <= '0';
      if rst_n = '0' then
        state  <= S_IDLE;
        errs   <= (others => '0');
        run_l  <= '0';
        pass_l <= '0';
        fail_l <= '0';
      else
        case state is
          when S_IDLE =>
            if pressed(1) = '1' and SW(9) = '0' then
              addr   <= (others => '0');
              lfsr   <= SEED;
              errs   <= (others => '0');
              run_l  <= '1';
              pass_l <= '0';
              fail_l <= '0';
              state  <= S_WR;
            elsif pressed(2) = '1' and SW(9) = '1' then
              req     <= '1';
              we      <= '1';
              c_addr  <= "00000000000000" & SW(3 downto 0);
              c_wdata <= "101010" & SW(8 downto 4) & not SW(8 downto 4);
              state   <= S_MW;
            elsif pressed(3) = '1' and SW(9) = '1' then
              req    <= '1';
              we     <= '0';
              c_addr <= "00000000000000" & SW(3 downto 0);
              state  <= S_MR;
            end if;

          when S_WR =>
            w := pat(SW(1 downto 0), addr, lfsr);
            if SW(8) = '1' and addr = FAULT_ADR then
              w(0) := not w(0);
            end if;
            req     <= '1';
            we      <= '1';
            c_addr  <= addr;
            c_wdata <= w;
            state   <= S_WRW;

          when S_WRW =>
            if c_done = '1' then
              if addr = LAST then
                addr  <= (others => '0');
                lfsr  <= SEED;
                state <= S_RD;
              else
                addr  <= std_logic_vector(unsigned(addr) + 1);
                lfsr  <= nxt(lfsr);
                state <= S_WR;
              end if;
            end if;

          when S_RD =>
            req    <= '1';
            we     <= '0';
            c_addr <= addr;
            state  <= S_RDW;

          when S_RDW =>
            if c_done = '1' then
              if c_rdata /= pat(SW(1 downto 0), addr, lfsr) then
                if errs /= 1023 then errs <= errs + 1; end if;
              end if;
              if addr = LAST then
                state <= S_FIN;
              else
                addr  <= std_logic_vector(unsigned(addr) + 1);
                lfsr  <= nxt(lfsr);
                state <= S_RD;
              end if;
            end if;

          when S_FIN =>
            run_l <= '0';
            if errs = 0 then pass_l <= '1'; else fail_l <= '1'; end if;
            state <= S_IDLE;

          when S_MW =>
            if c_done = '1' then state <= S_IDLE; end if;

          when S_MR =>
            if c_done = '1' then
              rd_hold <= c_rdata(9 downto 0);
              state   <= S_IDLE;
            end if;
        end case;
      end if;
    end if;
  end process;
end architecture;
