-- ============================================================================
-- SAP-1 : Memoria RAM 16 x 8
--   CE' = '0' -> la palabra direccionada por el MAR se coloca en el bus W
--   Puerto de programacion (equivale a los switches S1-S4 del libro):
--     prog_we = '1' escribe prog_din en prog_addr
--   Puerto de monitor: lectura asincrona para mostrar la RAM en los displays
--
--   Contenido inicial = programa ejemplo del Cap. 10:  16 + 20 + 24 - 4 = 56 (38H)
--     0H LDA 9H   (09H)       9H  10H  (16)
--     1H ADD AH   (1AH)       AH  14H  (20)
--     2H ADD BH   (1BH)       BH  18H  (24)
--     3H SUB CH   (2CH)       CH  04H  (4)
--     4H OUT      (E0H)
--     5H HLT      (F0H)
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity ram16x8 is
    port (
        clk       : in  std_logic;
        -- lado CPU
        addr      : in  std_logic_vector(3 downto 0);
        dout      : out std_logic_vector(7 downto 0);
        -- programacion manual
        prog_we   : in  std_logic;
        prog_addr : in  std_logic_vector(3 downto 0);
        prog_din  : in  std_logic_vector(7 downto 0);
        -- monitor
        mon_addr  : in  std_logic_vector(3 downto 0);
        mon_dout  : out std_logic_vector(7 downto 0);
        -- monitor serial (listado por PuTTY)
        ser_addr  : in  std_logic_vector(3 downto 0);
        ser_dout  : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of ram16x8 is
    type ram_t is array (0 to 15) of std_logic_vector(7 downto 0);
    signal mem : ram_t := (
        0  => x"09",   -- LDA 9H
        1  => x"1A",   -- ADD AH
        2  => x"1B",   -- ADD BH
        3  => x"2C",   -- SUB CH
        4  => x"E0",   -- OUT
        5  => x"F0",   -- HLT
        6  => x"FF",
        7  => x"FF",
        8  => x"FF",
        9  => x"10",   -- 16
        10 => x"14",   -- 20
        11 => x"18",   -- 24
        12 => x"04",   -- 4
        13 => x"FF",
        14 => x"FF",
        15 => x"FF"
    );
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if prog_we = '1' then
                mem(to_integer(unsigned(prog_addr))) <= prog_din;
            end if;
        end if;
    end process;

    dout     <= mem(to_integer(unsigned(addr)));
    mon_dout <= mem(to_integer(unsigned(mon_addr)));
    ser_dout <= mem(to_integer(unsigned(ser_addr)));
end architecture;
