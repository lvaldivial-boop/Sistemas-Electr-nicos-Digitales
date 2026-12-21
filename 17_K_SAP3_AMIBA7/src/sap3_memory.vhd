-- ============================================================================
-- SAP-3 : memoria de 64 KB (0000H-FFFFH) en BRAM de doble puerto
--   Toda la memoria es RAM; el monitor esta hecho en hardware y los programas
--   del usuario empiezan en 0800H, como en el SAP-2.
--   Puerto A: CPU (o el panel en modo PROG).   Puerto B: monitor de PuTTY.
--   Lectura sincrona (1 ciclo de 50 MHz), mucho mas rapida que un estado T.
--
--   Contenido inicial: ejemplo 12-1 del libro, 700 + 900 = 1600 (0640H) en HL,
--   y una subrutina que manda H y L al puerto 3.
--     0800 LXI SP,E000   0803 MVI A,00   0805 MVI B,02   0807 MVI C,BC
--     0809 MVI D,03      080B MVI E,84   080D ADD C      080E ADD E
--     080F MOV L,A       0810 MVI A,00   0812 ADC B      0813 ADC D
--     0814 MOV H,A       0815 CALL 0820  0818 HLT
--     0820 MOV A,H       0821 OUT 03     0823 MOV A,L    0824 OUT 03   0826 RET
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sap3_memory is
    port (
        clk    : in  std_logic;
        -- puerto A
        a_addr : in  std_logic_vector(15 downto 0);
        a_we   : in  std_logic;
        a_din  : in  std_logic_vector(7 downto 0);
        a_dout : out std_logic_vector(7 downto 0);
        -- puerto B
        b_addr : in  std_logic_vector(15 downto 0);
        b_we   : in  std_logic;
        b_din  : in  std_logic_vector(7 downto 0);
        b_dout : out std_logic_vector(7 downto 0)
    );
end entity;

architecture rtl of sap3_memory is
    type ram_t is array (0 to 65535) of std_logic_vector(7 downto 0);

    function init_ram return ram_t is
        variable r : ram_t := (others => (others => '0'));
        type p1_t is array (0 to 24) of std_logic_vector(7 downto 0);
        type p2_t is array (0 to 6) of std_logic_vector(7 downto 0);
        constant P1 : p1_t := (x"31", x"00", x"E0", x"3E", x"00", x"06", x"02", x"0E", x"BC",
                               x"16", x"03", x"1E", x"84", x"81", x"83", x"6F", x"3E", x"00",
                               x"88", x"8A", x"67", x"CD", x"20", x"08", x"76");
        constant P2 : p2_t := (x"7C", x"D3", x"03", x"7D", x"D3", x"03", x"C9");
    begin
        for i in P1'range loop
            r(16#0800# + i) := P1(i);
        end loop;
        for i in P2'range loop
            r(16#0820# + i) := P2(i);
        end loop;
        return r;
    end function;

    shared variable mem : ram_t := init_ram;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            if a_we = '1' then
                mem(to_integer(unsigned(a_addr))) := a_din;
            end if;
            a_dout <= mem(to_integer(unsigned(a_addr)));
        end if;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if b_we = '1' then
                mem(to_integer(unsigned(b_addr))) := b_din;
            end if;
            b_dout <= mem(to_integer(unsigned(b_addr)));
        end if;
    end process;
end architecture;
