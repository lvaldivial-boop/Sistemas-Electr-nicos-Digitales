-- sram_uart_logica.vhd : APENDICE B - la logica de comandos de la sesion 12 sin sus tres submodulos.
-- Es el mismo codigo de sram_uart.vhd; uart_rx, uart_tx y sram_ctrl quedan fuera para usarlos como
-- simbolos separados en el esquematico sesion12_integrador_esq.bdf (Quartus).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sram_uart_logica is
  port (
    clk      : in  std_logic;                      -- CLOCK_50
    KEY      : in  std_logic_vector(0 downto 0);   -- KEY[0] reset (activo en bajo)
    rx_data  : in  std_logic_vector(7 downto 0);   -- de uart_rx
    rx_valid : in  std_logic;
    tx_busy  : in  std_logic;                      -- de uart_tx
    c_rdata  : in  std_logic_vector(15 downto 0);  -- de sram_ctrl
    c_done   : in  std_logic;
    c_busy   : in  std_logic;                      -- (no se usa en la logica)
    rst_n    : out std_logic;                      -- reset hacia los modulos
    tx_start : out std_logic;
    tx_data  : out std_logic_vector(7 downto 0);
    req      : out std_logic;
    we       : out std_logic;
    c_addr   : out std_logic_vector(17 downto 0);
    c_wdata  : out std_logic_vector(15 downto 0);
    LEDR     : out std_logic_vector(9 downto 0);
    LEDG     : out std_logic_vector(2 downto 0)
  );
end entity;

architecture rtl of sram_uart_logica is
  constant SEED      : std_logic_vector(15 downto 0) := x"ACE1";
  constant LAST      : std_logic_vector(17 downto 0) := (others => '1');
  constant FAULT_ADR : std_logic_vector(17 downto 0) := "01" & x"2345";

  type state_t is (S_INIT, S_IDLE, S_DISP, S_SEND_A, S_SEND_B, S_SEND_W,
                   S_T_START, S_WR, S_WRW, S_RD, S_RDW, S_FIN, S_MIO, S_MIOW, S_MIOM);
  signal state, after_send : state_t := S_INIT;

  subtype byte_t is std_logic_vector(7 downto 0);
  type buf_t is array (0 to 127) of byte_t;
  signal msgbuf  : buf_t := (others => x"00");
  signal msg_len : integer range 0 to 128 := 0;
  signal msg_idx : integer range 0 to 128 := 0;

  signal k1, k2  : std_logic := '1';
  signal rst_n_s   : std_logic;

  -- UART
  signal tx_start_s : std_logic := '0';
  signal tx_data_s  : byte_t := x"00";
  signal last_rx  : byte_t := x"00";

  -- SRAM
  signal req_s, we_s : std_logic := '0';
  signal c_addr_s   : std_logic_vector(17 downto 0) := (others => '0');
  signal c_wdata_s  : std_logic_vector(15 downto 0) := (others => '0');

  -- prueba
  signal addr      : std_logic_vector(17 downto 0) := (others => '0');
  signal lfsr      : std_logic_vector(15 downto 0) := SEED;
  signal errs      : unsigned(19 downto 0) := (others => '0');
  signal first_err : std_logic_vector(17 downto 0) := (others => '0');
  signal pat_sel   : std_logic_vector(1 downto 0) := "00";
  signal fault     : std_logic := '0';
  signal last_res  : integer range 0 to 2 := 0;     -- 0 ninguno, 1 PASS, 2 FAIL
  signal run_l, pass_l, fail_l : std_logic := '0';

  -- comandos R / W
  signal mode    : integer range 0 to 3 := 0;       -- 0 libre, 1 R:dir, 2 W:dir, 3 W:dato
  signal acc_a   : std_logic_vector(19 downto 0) := (others => '0');
  signal acc_d   : std_logic_vector(15 downto 0) := (others => '0');
  signal rd_data : std_logic_vector(15 downto 0) := (others => '0');
  signal is_wr   : std_logic := '0';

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

  function to_byte(c : character) return byte_t is
  begin
    return std_logic_vector(to_unsigned(character'pos(c), 8));
  end function;

  function hexchar(n : std_logic_vector(3 downto 0)) return character is
  begin
    if unsigned(n) < 10 then
      return character'val(48 + to_integer(unsigned(n)));
    else
      return character'val(55 + to_integer(unsigned(n)));
    end if;
  end function;

  -- valor de un caracter hexadecimal ASCII; ok = false si no es hexadecimal
  procedure hexval(ch : in byte_t; ok : out boolean; v : out std_logic_vector(3 downto 0)) is
    variable u : integer;
  begin
    u  := to_integer(unsigned(ch));
    ok := true;
    v  := "0000";
    if u >= 48 and u <= 57 then
      v := std_logic_vector(to_unsigned(u - 48, 4));
    elsif u >= 65 and u <= 70 then
      v := std_logic_vector(to_unsigned(u - 55, 4));
    elsif u >= 97 and u <= 102 then
      v := std_logic_vector(to_unsigned(u - 87, 4));
    else
      ok := false;
    end if;
  end procedure;
begin
  rst_n_s <= k2;
  rst_n <= rst_n_s; tx_start <= tx_start_s; tx_data <= tx_data_s;
  req <= req_s; we <= we_s; c_addr <= c_addr_s; c_wdata <= c_wdata_s;
  LEDG  <= fail_l & pass_l & run_l;
  LEDR  <= std_logic_vector(errs(9 downto 0));

  process (clk)
    variable b       : buf_t;
    variable p       : integer range 0 to 128;
    variable bid     : integer range 0 to 15;
    variable do_b    : boolean;
    variable nx      : state_t;
    variable w       : std_logic_vector(15 downto 0);
    variable ok      : boolean;
    variable hv      : std_logic_vector(3 downto 0);
    variable ch      : byte_t;
    variable echo_c  : byte_t;

    procedure addc(c : in character) is
    begin
      b(p) := to_byte(c);
      p := p + 1;
    end procedure;

    procedure add(s : in string) is
    begin
      for i in s'range loop
        addc(s(i));
      end loop;
    end procedure;

    procedure add_hex(v : in std_logic_vector) is
      variable t : std_logic_vector(v'length - 1 downto 0);
    begin
      t := v;
      for i in 0 to (v'length / 4) - 1 loop
        addc(hexchar(t(v'length - 1 - 4*i downto v'length - 4 - 4*i)));
      end loop;
    end procedure;

    procedure crlf is
    begin
      addc(character'val(13));
      addc(character'val(10));
    end procedure;

    procedure build(id : in integer; echo : in byte_t) is
    begin
      p := 0;
      b := (others => x"00");
      case id is
        when 0 =>
          crlf;
          add("SRAM-UART listo. ? = ayuda");
          crlf;
        when 1 =>
          crlf;
          add("Probando 262144 posiciones...");
          crlf;
        when 3 =>
          crlf;
          add("Patron=");
          addc(character'val(48 + to_integer(unsigned(pat_sel))));
          add(" Falla=");
          if fault = '1' then addc('1'); else addc('0'); end if;
          add(" Ultimo=");
          if last_res = 1 then
            add("PASS");
          elsif last_res = 2 then
            add("FAIL");
          else
            add("----");
          end if;
          crlf;
        when 4 =>
          add("PASS: 0 errores");
          crlf;
        when 5 =>
          add("FAIL: errores=");
          add_hex(std_logic_vector(errs));
          add(" primera=");
          add_hex("00" & first_err);
          crlf;
        when 6 =>
          add("R ");
          add_hex("00" & acc_a(17 downto 0));
          add(" = ");
          add_hex(rd_data);
          crlf;
        when 7 =>
          add("W ");
          add_hex("00" & acc_a(17 downto 0));
          add(" <- ");
          add_hex(acc_d);
          crlf;
        when 8 =>
          crlf;
          add("Comandos:");
          crlf;
          add(" T=prueba 0-3=patron F=falla S=estado");
          crlf;
          add(" R<dir>  W<dir>,<dato> (hex)  ?=ayuda");
          crlf;
        when others =>                          -- eco del caracter recibido
          if echo = x"0D" then
            crlf;
          else
            b(p) := echo;
            p := p + 1;
          end if;
      end case;
    end procedure;
  begin
    if rising_edge(clk) then
      k1 <= KEY(0);
      k2 <= k1;
      req_s      <= '0';
      tx_start_s <= '0';
      do_b     := false;
      bid      := 0;
      nx       := S_IDLE;
      echo_c   := last_rx;

      if rst_n_s = '0' then
        state    <= S_INIT;
        errs     <= (others => '0');
        run_l    <= '0';
        pass_l   <= '0';
        fail_l   <= '0';
        mode     <= 0;
        last_res <= 0;
      else
        case state is
          when S_INIT =>
            do_b := true; bid := 0; nx := S_IDLE;

          when S_IDLE =>
            if rx_valid = '1' then
              last_rx <= rx_data;
              echo_c  := rx_data;
              do_b := true; bid := 9; nx := S_DISP;     -- primero el eco
            end if;

          when S_DISP =>
            ch := last_rx;
            hexval(ch, ok, hv);
            state <= S_IDLE;
            if mode = 0 then
              case ch is
                when x"54" | x"74" =>                    -- 'T' 't'
                  do_b := true; bid := 1; nx := S_T_START;
                when x"30" | x"31" | x"32" | x"33" =>    -- '0'..'3'
                  pat_sel <= ch(1 downto 0);
                  do_b := true; bid := 3; nx := S_IDLE;
                when x"46" | x"66" =>                    -- 'F' 'f'
                  fault <= not fault;
                  do_b := true; bid := 3; nx := S_IDLE;
                when x"53" | x"73" =>                    -- 'S' 's'
                  do_b := true; bid := 3; nx := S_IDLE;
                when x"52" | x"72" =>                    -- 'R' 'r'
                  mode <= 1; acc_a <= (others => '0');
                when x"57" | x"77" =>                    -- 'W' 'w'
                  mode <= 2; acc_a <= (others => '0'); acc_d <= (others => '0');
                when x"3F" | x"48" | x"68" =>            -- '?' 'H' 'h'
                  do_b := true; bid := 8; nx := S_IDLE;
                when others =>
                  null;
              end case;
            else
              if ok then
                if mode = 3 then
                  acc_d <= acc_d(11 downto 0) & hv;
                else
                  acc_a <= acc_a(15 downto 0) & hv;
                end if;
              elsif ch = x"20" or ch = x"2C" or ch = x"3A" then   -- espacio , :
                if mode = 2 then mode <= 3; end if;
              elsif ch = x"0D" then                                -- Enter: ejecutar
                if mode = 1 then is_wr <= '0'; else is_wr <= '1'; end if;
                mode  <= 0;
                state <= S_MIO;
              end if;
            end if;

          when S_SEND_A =>
            if msg_idx = msg_len then
              state <= after_send;
            elsif tx_busy = '0' then
              tx_start_s <= '1';
              tx_data_s  <= msgbuf(msg_idx);
              msg_idx  <= msg_idx + 1;
              state    <= S_SEND_B;
            end if;
          when S_SEND_B =>
            state <= S_SEND_W;
          when S_SEND_W =>
            state <= S_SEND_A;

          -- ---------------- prueba completa ----------------
          when S_T_START =>
            addr      <= (others => '0');
            lfsr      <= SEED;
            errs      <= (others => '0');
            first_err <= (others => '0');
            run_l     <= '1';
            pass_l    <= '0';
            fail_l    <= '0';
            state     <= S_WR;

          when S_WR =>
            w := pat(pat_sel, addr, lfsr);
            if fault = '1' and addr = FAULT_ADR then
              w(0) := not w(0);
            end if;
            req_s     <= '1';
            we_s      <= '1';
            c_addr_s  <= addr;
            c_wdata_s <= w;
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
            req_s    <= '1';
            we_s     <= '0';
            c_addr_s <= addr;
            state  <= S_RDW;

          when S_RDW =>
            if c_done = '1' then
              if c_rdata /= pat(pat_sel, addr, lfsr) then
                if errs = 0 then first_err <= addr; end if;
                errs <= errs + 1;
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
            if errs = 0 then
              pass_l <= '1'; last_res <= 1;
              do_b := true; bid := 4; nx := S_IDLE;
            else
              fail_l <= '1'; last_res <= 2;
              do_b := true; bid := 5; nx := S_IDLE;
            end if;

          -- ---------------- lectura / escritura manual ----------------
          when S_MIO =>
            req_s    <= '1';
            c_addr_s <= acc_a(17 downto 0);
            if is_wr = '1' then
              we_s      <= '1';
              c_wdata_s <= acc_d;
            else
              we_s      <= '0';
            end if;
            state <= S_MIOW;

          when S_MIOW =>
            if c_done = '1' then
              rd_data <= c_rdata;
              state   <= S_MIOM;
            end if;

          when S_MIOM =>                               -- rd_data ya esta actualizado
            if is_wr = '1' then
              do_b := true; bid := 7; nx := S_IDLE;
            else
              do_b := true; bid := 6; nx := S_IDLE;
            end if;
        end case;

        -- construir y enviar un mensaje (usa el valor actual de los registros)
        if do_b then
          build(bid, echo_c);
          msgbuf     <= b;
          msg_len    <= p;
          msg_idx    <= 0;
          after_send <= nx;
          state      <= S_SEND_A;
        end if;
      end if;
    end if;
  end process;
end architecture;
