-- ============================================================================
-- FIFO de 8 bits hecha con registros y contador explicito
-- (para no perder caracteres al pegar un programa en PuTTY)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity fifo8 is
    generic (DEPTH : natural := 64);
    port (
        clk   : in  std_logic;
        wr    : in  std_logic;
        din   : in  std_logic_vector(7 downto 0);
        rd    : in  std_logic;
        dout  : out std_logic_vector(7 downto 0);
        empty : out std_logic;
        clr   : in  std_logic := '0'            -- vacia la cola (opcional)
    );
end entity;

architecture rtl of fifo8 is
    type mem_t is array (0 to DEPTH - 1) of std_logic_vector(7 downto 0);
    signal mem   : mem_t := (others => (others => '0'));
    signal wp    : natural range 0 to DEPTH - 1 := 0;
    signal rp    : natural range 0 to DEPTH - 1 := 0;
    signal count : natural range 0 to DEPTH := 0;
    signal do_wr, do_rd : boolean;
begin
    do_wr <= wr = '1' and count < DEPTH;
    do_rd <= rd = '1' and count > 0;

    process (clk)
    begin
        if rising_edge(clk) then
            if clr = '1' then
                wp <= 0; rp <= 0; count <= 0;
            elsif do_wr then
                mem(wp) <= din;
                if wp = DEPTH - 1 then wp <= 0; else wp <= wp + 1; end if;
            end if;
            if clr = '0' and do_rd then
                if rp = DEPTH - 1 then rp <= 0; else rp <= rp + 1; end if;
            end if;
            if clr = '1' then
                null;
            elsif do_wr and not do_rd then
                count <= count + 1;
            elsif do_rd and not do_wr then
                count <= count - 1;
            end if;
        end if;
    end process;

    dout  <= mem(rp);
    empty <= '1' when count = 0 else '0';
end architecture;
