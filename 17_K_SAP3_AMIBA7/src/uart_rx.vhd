-- ============================================================================
-- Receptor UART 8N1 con sobremuestreo x16 y voto de mayoria (3 muestras)
--   Estilo clasico y robusto; contadores unsigned explicitos.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    generic (
        CLK_HZ : natural := 50_000_000;
        BAUD   : natural := 115_200
    );
    port (
        clk   : in  std_logic;
        rx    : in  std_logic;
        data  : out std_logic_vector(7 downto 0);
        valid : out std_logic          -- pulso de 1 ciclo con dato nuevo
    );
end entity;

architecture rtl of uart_rx is
    constant OS_DIV : natural := CLK_HZ / (BAUD * 16);       -- 27 a 50 MHz
    signal div      : unsigned(7 downto 0) := (others => '0');
    signal tick     : std_logic := '0';

    signal r0, r1, r2 : std_logic := '1';                    -- sincronizador
    signal hist     : std_logic_vector(2 downto 0) := "111"; -- ultimas 3 muestras
    signal rxm      : std_logic := '1';                      -- valor por mayoria

    type st_t is (S_IDLE, S_START, S_DATA, S_STOP);
    signal st       : st_t := S_IDLE;
    signal ph       : unsigned(3 downto 0) := (others => '0'); -- fase dentro del bit (0..15)
    signal nb       : unsigned(2 downto 0) := (others => '0'); -- numero de bit
    signal sh       : std_logic_vector(7 downto 0) := (others => '0');
    signal d_r      : std_logic_vector(7 downto 0) := (others => '0');
    signal v_r      : std_logic := '0';
begin
    -- base de tiempo: un tick 16 veces por bit
    process (clk)
    begin
        if rising_edge(clk) then
            if div = OS_DIV - 1 then
                div  <= (others => '0');
                tick <= '1';
            else
                div  <= div + 1;
                tick <= '0';
            end if;
        end if;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            r0  <= rx;
            r1  <= r0;
            r2  <= r1;
            v_r <= '0';
            if tick = '1' then
                hist <= hist(1 downto 0) & r2;
                -- mayoria de 3
                if (hist(1) = '1' and hist(0) = '1') or (hist(1) = '1' and r2 = '1') or
                   (hist(0) = '1' and r2 = '1') then
                    rxm <= '1';
                else
                    rxm <= '0';
                end if;

                case st is
                    when S_IDLE =>
                        ph <= (others => '0');
                        if rxm = '0' then             -- posible bit de inicio
                            st <= S_START;
                        end if;
                    when S_START =>
                        if ph = 6 then                -- ~mitad del bit de inicio
                            ph <= (others => '0');
                            if rxm = '0' then
                                st <= S_DATA;
                                nb <= (others => '0');
                            else
                                st <= S_IDLE;         -- era ruido
                            end if;
                        else
                            ph <= ph + 1;
                        end if;
                    when S_DATA =>
                        if ph = 15 then               -- mitad del siguiente bit
                            ph <= (others => '0');
                            sh <= rxm & sh(7 downto 1);   -- LSB primero
                            if nb = 7 then
                                st <= S_STOP;
                            else
                                nb <= nb + 1;
                            end if;
                        else
                            ph <= ph + 1;
                        end if;
                    when S_STOP =>
                        if ph = 15 then
                            ph <= (others => '0');
                            st <= S_IDLE;
                            if rxm = '1' then
                                d_r <= sh;
                                v_r <= '1';
                            end if;
                        else
                            ph <= ph + 1;
                        end if;
                end case;
            end if;
        end if;
    end process;

    data  <= d_r;
    valid <= v_r;
end architecture;
