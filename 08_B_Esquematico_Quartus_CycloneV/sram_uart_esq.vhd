-- sram_uart_esq.vhd : APENDICE B - el esquematico sesion12_integrador_esq.bdf escrito como VHDL estructural,
-- solo para simularlo en ModelSim. Cada senal interna tiene el nombre del cable de la tabla B.3.
-- En Quartus NO agregues este archivo: ahi el modulo superior es el .bdf.
library ieee;
use ieee.std_logic_1164.all;

entity sram_uart_esq is
  port (
    CLOCK_50  : in    std_logic;
    KEY       : in    std_logic_vector(0 downto 0);
    LEDR      : out   std_logic_vector(9 downto 0);
    LEDG      : out   std_logic_vector(2 downto 0);
    UART_RX   : in    std_logic;
    UART_TX   : out   std_logic;
    SRAM_A    : out   std_logic_vector(17 downto 0);
    SRAM_D    : inout std_logic_vector(15 downto 0);
    SRAM_CE_N : out   std_logic;
    SRAM_OE_N : out   std_logic;
    SRAM_WE_N : out   std_logic;
    SRAM_LB_N : out   std_logic;
    SRAM_UB_N : out   std_logic
  );
end entity;

architecture estructura of sram_uart_esq is
  signal rst_n, rx_valid, tx_start, tx_busy, req, we, c_done, c_busy : std_logic;
  signal rx_data, tx_data : std_logic_vector(7 downto 0);
  signal c_addr           : std_logic_vector(17 downto 0);
  signal c_wdata, c_rdata : std_logic_vector(15 downto 0);
begin
  u_logica : entity work.sram_uart_logica
    port map (clk => CLOCK_50, KEY => KEY, rx_data => rx_data, rx_valid => rx_valid, tx_busy => tx_busy,
              c_rdata => c_rdata, c_done => c_done, c_busy => c_busy, rst_n => rst_n,
              tx_start => tx_start, tx_data => tx_data, req => req, we => we,
              c_addr => c_addr, c_wdata => c_wdata, LEDR => LEDR, LEDG => LEDG);

  u_rx : entity work.uart_rx
    port map (clk => CLOCK_50, rst_n => rst_n, rx => UART_RX, data => rx_data, valid => rx_valid);

  u_tx : entity work.uart_tx
    port map (clk => CLOCK_50, rst_n => rst_n, start => tx_start, data => tx_data, tx => UART_TX, busy => tx_busy);

  u_ctrl : entity work.sram_ctrl
    port map (clk => CLOCK_50, rst_n => rst_n, req => req, we => we, addr => c_addr, wdata => c_wdata,
              rdata => c_rdata, done => c_done, busy => c_busy,
              sram_a => SRAM_A, sram_d => SRAM_D, sram_ce_n => SRAM_CE_N, sram_oe_n => SRAM_OE_N,
              sram_we_n => SRAM_WE_N, sram_lb_n => SRAM_LB_N, sram_ub_n => SRAM_UB_N);
end architecture;
