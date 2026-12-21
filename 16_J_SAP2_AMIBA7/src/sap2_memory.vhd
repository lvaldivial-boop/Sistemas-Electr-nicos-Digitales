-- ============================================================================
-- SAP-2 : memoria de 64 KB (0000H-FFFFH) en BRAM de doble puerto
--   El libro usa 2 KB de ROM (0000H-07FFH, programa monitor) y 62 KB de RAM
--   (0800H-FFFFH). Aqui toda es RAM: el monitor esta hecho en hardware y los
--   programas del usuario empiezan en 0800H, como en el libro.
--   Puerto A: CPU (o el panel en modo PROG).   Puerto B: monitor de PuTTY.
--   Lectura sincrona (1 ciclo de 50 MHz), mucho mas rapida que un estado T.
--
--   Contenido inicial: multiplicacion 12 x 8 = 96 (60H) por sumas repetidas
--     0800 MVI A,00    0802 MVI B,0C    0804 MVI C,08
--     0806 ADD B       0807 DCR C       0808 JNZ 0806
--     080B OUT 03      080D HLT
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sap2_memory is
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

architecture rtl of sap2_memory is
    type ram_t is array (0 to 65535) of std_logic_vector(7 downto 0);

    function init_ram return ram_t is
        variable r : ram_t := (others => (others => '0'));
        type prog_t is array (0 to 13) of std_logic_vector(7 downto 0);
        constant P : prog_t := (x"3E", x"00", x"06", x"0C", x"0E", x"08", x"80",
                                x"0D", x"C2", x"06", x"08", x"D3", x"03", x"76");
    begin
        for i in P'range loop
            r(16#0800# + i) := P(i);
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
