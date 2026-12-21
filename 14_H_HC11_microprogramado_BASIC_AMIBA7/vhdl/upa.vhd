-- ==========================================================================
--  upa.vhd
--  Unidad de Procesos Aritméticos (Sección 5.3 y B.2.4).  Igual que en el
--  libro se divide en tres partes:
--    * UPA_in  : selecciona los operandos R y S
--    * ALU     : ejecuta la operación y calcula H, N, Z, V, C
--    * UPA_out : registro de resultado Y, registro de corrimiento Q y el
--                contador usado por el algoritmo de multiplicación (5.4.2)
--
--  usel (R, S): 0 (D,A)  1 (D,B)  2 (B,A)  3 (B,Y)  4 (0,D)  5 (A,B)
--               6 (Q,D)  7 (Q,DH)  8 (B,D)  9 (A,DH)  10 (DH,A)
--               D = parte baja del bus de datos, DH = parte alta
--               (6..10 se usan en ADDD, SUBD, CPX, CPY e IDIV)
--  uop        : 0 S+R+Cin  1 S-R-Cin  2 AND  3 OR  4 EOR  5 COM S  6 NEG S
--               7 S+1  8 S-1  9 ASL  10 LSR  11 ROL  12 ROR  13 ASR  14 S
--  selmux     : acarreo de entrada 0 '0', 1 '1', 2 C del CCR, 3 C de la UPA
--  hab        : Y <- resultado y guarda las banderas
--  uq         : 01 Q <- resultado ; 10 corrimiento a la derecha de C:Y:Q
--  ucnt       : 01 borra el contador ; 10 incrementa ; fc = (contador = 7)
-- ==========================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity upa is
  port (
    clk    : in  std_logic;
    ce     : in  std_logic;
    usel   : in  std_logic_vector(3 downto 0);
    uop    : in  std_logic_vector(3 downto 0);
    selmux : in  std_logic_vector(1 downto 0);
    hab    : in  std_logic;
    uq     : in  std_logic_vector(1 downto 0);
    ucnt   : in  std_logic_vector(1 downto 0);
    a, b   : in  std_logic_vector(7 downto 0);   -- acumuladores
    d      : in  std_logic_vector(7 downto 0);   -- parte baja del bus de datos
    dh     : in  std_logic_vector(7 downto 0);   -- parte alta del bus de datos
    c_ccr  : in  std_logic;                      -- acarreo del registro de estados
    y      : out std_logic_vector(7 downto 0);   -- resultado
    q      : out std_logic_vector(7 downto 0);   -- registro de corrimiento
    h_o, n_o, z_o, v_o, c_o : out std_logic;     -- banderas guardadas
    d7     : out std_logic;                      -- bit 7 del resultado
    qo     : out std_logic;                      -- bit 0 de Q
    fc     : out std_logic                       -- fin de cuenta
  );
end entity;

architecture rtl of upa is
  signal r_op, s_op : std_logic_vector(7 downto 0);
  signal cin        : std_logic;
  signal f          : std_logic_vector(7 downto 0);
  signal hf, nf, zf, vf, cf : std_logic;
  -- registros
  signal yr, qr     : std_logic_vector(7 downto 0) := (others => '0');
  signal hl, nl, zl, vl, cl : std_logic := '0';
  signal cnt        : unsigned(2 downto 0) := (others => '0');
begin
  -- ------------------------------------------------------------ UPA_in
  process (usel, a, b, d, dh, yr, qr)
  begin
    case to_integer(unsigned(usel)) is
      when 0      => r_op <= d;      s_op <= a;
      when 1      => r_op <= d;      s_op <= b;
      when 2      => r_op <= b;      s_op <= a;
      when 3      => r_op <= b;      s_op <= yr;
      when 4      => r_op <= x"00";  s_op <= d;
      when 5      => r_op <= a;      s_op <= b;
      when 6      => r_op <= qr;     s_op <= d;
      when 7      => r_op <= qr;     s_op <= dh;
      when 8      => r_op <= b;      s_op <= d;
      when 9      => r_op <= a;      s_op <= dh;
      when 10     => r_op <= dh;     s_op <= a;
      when others => r_op <= x"00";  s_op <= x"00";
    end case;
  end process;

  with selmux select
    cin <= '0'   when "00",
           '1'   when "01",
           c_ccr when "10",
           cl    when others;

  -- ------------------------------------------------------------ ALU
  process (uop, r_op, s_op, cin)
    variable s9, r9, t9 : unsigned(8 downto 0);
    variable t5         : unsigned(4 downto 0);
    variable c9         : unsigned(8 downto 0);
    variable c5         : unsigned(4 downto 0);
    variable res        : std_logic_vector(7 downto 0);
    variable h, v, c    : std_logic;
  begin
    s9 := unsigned('0' & s_op);
    r9 := unsigned('0' & r_op);
    c9 := (others => '0');  c9(0) := cin;
    c5 := (others => '0');  c5(0) := cin;
    h := '0';  v := '0';  c := '0';
    res := s_op;
    case to_integer(unsigned(uop)) is
      when 0 =>                                     -- suma
        t9  := s9 + r9 + c9;
        t5  := unsigned('0' & s_op(3 downto 0)) + unsigned('0' & r_op(3 downto 0)) + c5;
        res := std_logic_vector(t9(7 downto 0));
        c   := t9(8);
        h   := t5(4);
        v   := (s_op(7) and r_op(7) and not res(7)) or
               (not s_op(7) and not r_op(7) and res(7));
      when 1 =>                                     -- resta
        t9  := s9 - r9 - c9;
        res := std_logic_vector(t9(7 downto 0));
        c   := t9(8);                               -- préstamo
        v   := (s_op(7) and not r_op(7) and not res(7)) or
               (not s_op(7) and r_op(7) and res(7));
      when 2  => res := s_op and r_op;
      when 3  => res := s_op or r_op;
      when 4  => res := s_op xor r_op;
      when 5  => res := not s_op;  c := '1';
      when 6  =>
        res := std_logic_vector(0 - unsigned(s_op));
        if s_op /= x"00" then c := '1'; end if;
        if s_op  = x"80" then v := '1'; end if;
      when 7  =>
        res := std_logic_vector(unsigned(s_op) + 1);
        if s_op = x"7F" then v := '1'; end if;
      when 8  =>
        res := std_logic_vector(unsigned(s_op) - 1);
        if s_op = x"80" then v := '1'; end if;
      when 9  => res := s_op(6 downto 0) & '0';      c := s_op(7);  v := res(7) xor c;
      when 10 => res := '0' & s_op(7 downto 1);      c := s_op(0);  v := res(7) xor c;
      when 11 => res := s_op(6 downto 0) & cin;      c := s_op(7);  v := res(7) xor c;
      when 12 => res := cin & s_op(7 downto 1);      c := s_op(0);  v := res(7) xor c;
      when 13 => res := s_op(7) & s_op(7 downto 1);  c := s_op(0);  v := res(7) xor c;
      when others => res := s_op;
    end case;
    f  <= res;
    hf <= h;
    vf <= v;
    cf <= c;
    nf <= res(7);
    if res = x"00" then zf <= '1'; else zf <= '0'; end if;
  end process;

  -- ------------------------------------------------------------ UPA_out
  process (clk)
  begin
    if rising_edge(clk) then
      if ce = '1' then
        if hab = '1' then
          yr <= f;
          hl <= hf;  nl <= nf;  zl <= zf;  vl <= vf;  cl <= cf;
        elsif uq = "10" then
          yr <= cl & yr(7 downto 1);                -- C:Y:Q >> 1
          cl <= '0';
        end if;
        if uq = "01" then
          qr <= f;
        elsif uq = "10" then
          qr <= yr(0) & qr(7 downto 1);
        end if;
        if ucnt = "01" then
          cnt <= (others => '0');
        elsif ucnt = "10" then
          cnt <= cnt + 1;
        end if;
      end if;
    end if;
  end process;

  y   <= yr;
  q   <= qr;
  h_o <= hl;  n_o <= nl;  z_o <= zl;  v_o <= vl;  c_o <= cl;
  d7  <= yr(7);
  qo  <= qr(0);
  fc  <= '1' when cnt = "111" else '0';
end architecture;
