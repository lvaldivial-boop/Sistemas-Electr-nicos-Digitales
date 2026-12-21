// ============================================================
// PONG - GPU paso 2 - Cyclone V GX Starter Kit (C5G)
// ------------------------------------------------------------
// Controles:
//   Jugador 1 (izquierda, cian):     KEY3 = arriba, KEY2 = abajo
//   Jugador 2 (derecha, magenta):    KEY1 = arriba, KEY0 = abajo
//   CPU_RESET_n = reiniciar todo
// Gana el primero en llegar a 9. Al terminar, cualquier
// boton empieza una partida nueva.
// Usa video_timing y adv7513_init de video_comun.v
// ============================================================

module pong (
    input  wire        CLOCK_50_B5B,
    input  wire        CPU_RESET_n,
    input  wire [3:0]  KEY,          // activos en bajo
    output wire [1:0]  LEDG,
    output wire        HDMI_TX_CLK,
    output wire [23:0] HDMI_TX_D,
    output wire        HDMI_TX_DE,
    output wire        HDMI_TX_HS,
    output wire        HDMI_TX_VS,
    input  wire        HDMI_TX_INT,
    inout  wire        I2C_SCL,
    inout  wire        I2C_SDA
);
    wire clk50 = CLOCK_50_B5B;
    wire rst_n = CPU_RESET_n;

    reg [24:0] blink = 0;
    always @(posedge clk50) blink <= blink + 1'b1;
    assign LEDG[0] = blink[24];

    reg clk_pix = 1'b0;                       // 25 MHz
    always @(posedge clk50) clk_pix <= ~clk_pix;

    wire cfg_done;
    adv7513_init u_cfg (.clk50(clk50), .rst_n(rst_n),
                        .scl(I2C_SCL), .sda(I2C_SDA), .done(cfg_done));
    assign LEDG[1] = cfg_done;

    wire [9:0] x, y;
    wire       hs, vs, de;
    video_timing u_tim (.clk(clk_pix), .rst_n(rst_n),
                        .x(x), .y(y), .hs(hs), .vs(vs), .de(de));

    wire [23:0] rgb;
    pong_game u_game (.clk(clk_pix), .rst_n(rst_n), .key_n(KEY),
                      .x(x), .y(y), .vs(vs), .rgb(rgb));

    reg [23:0] d_r;
    reg        de_r, hs_r, vs_r;
    always @(posedge clk_pix) begin
        d_r  <= de ? rgb : 24'h000000;
        de_r <= de; hs_r <= hs; vs_r <= vs;
    end
    assign HDMI_TX_CLK = ~clk_pix;
    assign HDMI_TX_D   = d_r;
    assign HDMI_TX_DE  = de_r;
    assign HDMI_TX_HS  = hs_r;
    assign HDMI_TX_VS  = vs_r;
endmodule
