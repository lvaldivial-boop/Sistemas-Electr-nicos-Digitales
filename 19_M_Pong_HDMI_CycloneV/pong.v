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
// ============================================================
// Logica del juego + dibujo
// La logica se actualiza 1 vez por cuadro (60 Hz), al entrar
// al borrado vertical, asi la imagen nunca se "rompe".
// El dibujo decide el color de cada pixel (como un shader 2D).
// ============================================================
module pong_game (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [3:0]  key_n,
    input  wire [9:0]  x,
    input  wire [9:0]  y,
    input  wire        vs,
    output reg  [23:0] rgb
);
    // ---- Constantes del juego ----
    localparam SCR_W  = 640, SCR_H = 480;
    localparam PAD_W  = 10,  PAD_H = 64, PAD_SPD = 6;
    localparam P1_X   = 20;              // borde izquierdo paleta 1
    localparam P2_X   = 610;             // borde izquierdo paleta 2
    localparam BALL   = 8;
    localparam WIN    = 4'd9;

    // ---- Botones: sincronizar (vienen de otro dominio) ----
    reg [3:0] k1 = 4'hF, k2 = 4'hF;
    always @(posedge clk) begin k1 <= key_n; k2 <= k1; end
    wire p1_up = ~k2[3], p1_dn = ~k2[2];
    wire p2_up = ~k2[1], p2_dn = ~k2[0];
    wire any_key = ~&k2;

    // ---- Pulso de "nuevo cuadro" ----
    reg  vs_d = 1'b1;
    always @(posedge clk) vs_d <= vs;
    wire frame = vs_d & ~vs;

    // ---- Estado del juego ----
    reg [9:0] pad1, pad2;                // y superior de cada paleta
    reg [9:0] bx, by;                    // esquina superior izq. de la pelota
    reg       dir_x, dir_y;              // dir_x: 1 = izquierda, dir_y: 1 = arriba
    reg [2:0] spd_x, spd_y;
    reg [3:0] score1, score2;
    reg [6:0] serve_wait;                // pausa antes de sacar
    reg       game_over;

    // Centros para calcular el "efecto" al pegarle
    wire [9:0] ball_c = by + BALL/2;
    wire [9:0] pad1_c = pad1 + PAD_H/2;
    wire [9:0] pad2_c = pad2 + PAD_H/2;

    // Angulo segun donde pega en la paleta: 0..4
    function [2:0] spin;
        input [9:0] diff;
        begin
            spin = (diff[9:3] > 4) ? 3'd4 : diff[5:3];
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pad1 <= (SCR_H - PAD_H) / 2;  pad2 <= (SCR_H - PAD_H) / 2;
            bx <= (SCR_W - BALL) / 2;     by <= (SCR_H - BALL) / 2;
            dir_x <= 1'b0; dir_y <= 1'b0; spd_x <= 3'd3; spd_y <= 3'd1;
            score1 <= 0; score2 <= 0; serve_wait <= 7'd90; game_over <= 1'b0;
        end else if (frame) begin
            // --- Paletas ---
            if (p1_up) pad1 <= (pad1 < PAD_SPD) ? 10'd0 : pad1 - PAD_SPD;
            else if (p1_dn) pad1 <= (pad1 > SCR_H - PAD_H - PAD_SPD) ? SCR_H - PAD_H : pad1 + PAD_SPD;
            if (p2_up) pad2 <= (pad2 < PAD_SPD) ? 10'd0 : pad2 - PAD_SPD;
            else if (p2_dn) pad2 <= (pad2 > SCR_H - PAD_H - PAD_SPD) ? SCR_H - PAD_H : pad2 + PAD_SPD;

            if (game_over) begin
                // Esperar 2 s y luego un boton para jugar otra vez
                if (serve_wait != 0)
                    serve_wait <= serve_wait - 1'b1;
                else if (any_key) begin
                    score1 <= 0; score2 <= 0; game_over <= 1'b0; serve_wait <= 7'd90;
                end
            end else if (serve_wait != 0) begin
                serve_wait <= serve_wait - 1'b1;      // pelota quieta
            end else begin
                // --- Movimiento vertical y rebote arriba/abajo ---
                if (dir_y) begin
                    if (by <= spd_y) begin by <= 0; dir_y <= 1'b0; end
                    else by <= by - spd_y;
                end else begin
                    if (by + spd_y >= SCR_H - BALL) begin by <= SCR_H - BALL; dir_y <= 1'b1; end
                    else by <= by + spd_y;
                end

                // --- Movimiento horizontal, paletas y puntos ---
                if (dir_x) begin
                    // Hacia la izquierda: cruza la cara de la paleta 1?
                    if (bx >= P1_X + PAD_W && bx < P1_X + PAD_W + spd_x &&
                        by + BALL > pad1 && by < pad1 + PAD_H) begin
                        bx    <= P1_X + PAD_W;
                        dir_x <= 1'b0;
                        if (spd_x < 3'd7) spd_x <= spd_x + 1'b1;
                        if (ball_c >= pad1_c) begin dir_y <= 1'b0; spd_y <= spin(ball_c - pad1_c); end
                        else                  begin dir_y <= 1'b1; spd_y <= spin(pad1_c - ball_c); end
                    end else if (bx < spd_x) begin
                        // Punto para el jugador 2
                        score2 <= score2 + 1'b1;
                        if (score2 + 1'b1 == WIN) game_over <= 1'b1;
                        bx <= (SCR_W - BALL) / 2; by <= (SCR_H - BALL) / 2;
                        dir_x <= 1'b1; dir_y <= ~dir_y; spd_x <= 3'd3; spd_y <= 3'd1;
                        serve_wait <= (score2 + 1'b1 == WIN) ? 7'd120 : 7'd60;
                    end else
                        bx <= bx - spd_x;
                end else begin
                    // Hacia la derecha: cruza la cara de la paleta 2?
                    if (bx + BALL <= P2_X && bx + BALL + spd_x > P2_X &&
                        by + BALL > pad2 && by < pad2 + PAD_H) begin
                        bx    <= P2_X - BALL;
                        dir_x <= 1'b1;
                        if (spd_x < 3'd7) spd_x <= spd_x + 1'b1;
                        if (ball_c >= pad2_c) begin dir_y <= 1'b0; spd_y <= spin(ball_c - pad2_c); end
                        else                  begin dir_y <= 1'b1; spd_y <= spin(pad2_c - ball_c); end
                    end else if (bx + BALL + spd_x >= SCR_W) begin
                        // Punto para el jugador 1
                        score1 <= score1 + 1'b1;
                        if (score1 + 1'b1 == WIN) game_over <= 1'b1;
                        bx <= (SCR_W - BALL) / 2; by <= (SCR_H - BALL) / 2;
                        dir_x <= 1'b0; dir_y <= ~dir_y; spd_x <= 3'd3; spd_y <= 3'd1;
                        serve_wait <= (score1 + 1'b1 == WIN) ? 7'd120 : 7'd60;
                    end else
                        bx <= bx + spd_x;
                end
            end
        end
    end

    // ========================================================
    // Dibujo
    // ========================================================
    // Digitos estilo display de 7 segmentos (24x40 px)
    function [6:0] seg7;                  // {a,b,c,d,e,f,g}
        input [3:0] n;
        case (n)
            0: seg7 = 7'h7E;  1: seg7 = 7'h30;  2: seg7 = 7'h6D;
            3: seg7 = 7'h79;  4: seg7 = 7'h33;  5: seg7 = 7'h5B;
            6: seg7 = 7'h5F;  7: seg7 = 7'h70;  8: seg7 = 7'h7F;
            default: seg7 = 7'h7B;
        endcase
    endfunction

    function digit_px;                    // 1 si (lx,ly) cae en un segmento encendido
        input [6:0] s;
        input [9:0] lx, ly;
        begin
            digit_px = (s[6] && ly <  4)                       // a
                     | (s[5] && lx >= 20 && ly < 20)            // b
                     | (s[4] && lx >= 20 && ly >= 20)           // c
                     | (s[3] && ly >= 36)                       // d
                     | (s[2] && lx <  4  && ly >= 20)           // e
                     | (s[1] && lx <  4  && ly < 20)            // f
                     | (s[0] && ly >= 18 && ly < 22);           // g
        end
    endfunction

    localparam D1_X = 270, D2_X = 346, D_Y = 20;
    wire in_d1 = (x >= D1_X && x < D1_X + 24 && y >= D_Y && y < D_Y + 40);
    wire in_d2 = (x >= D2_X && x < D2_X + 24 && y >= D_Y && y < D_Y + 40);
    wire score_px = (in_d1 && digit_px(seg7(score1), x - D1_X, y - D_Y))
                  | (in_d2 && digit_px(seg7(score2), x - D2_X, y - D_Y));

    wire pad1_px = (x >= P1_X && x < P1_X + PAD_W && y >= pad1 && y < pad1 + PAD_H);
    wire pad2_px = (x >= P2_X && x < P2_X + PAD_W && y >= pad2 && y < pad2 + PAD_H);
    wire ball_px = !game_over && (x >= bx && x < bx + BALL && y >= by && y < by + BALL);
    wire net_px  = (x >= 318 && x < 322 && y[4] == 1'b0);   // red punteada

    // Fondo: al terminar, la mitad del ganador se pinta de verde
    wire p1_won   = game_over && (score1 == WIN);
    wire p2_won   = game_over && (score2 == WIN);
    wire win_half = (p1_won && x < 320) || (p2_won && x >= 320);

    always @(*) begin
        if      (score_px) rgb = 24'hFFFFFF;
        else if (ball_px)  rgb = 24'hFFFF00;   // amarillo
        else if (pad1_px)  rgb = 24'h00E0FF;   // cian
        else if (pad2_px)  rgb = 24'hFF40FF;   // magenta
        else if (net_px)   rgb = 24'h606060;   // gris
        else if (win_half) rgb = 24'h004000;   // verde oscuro
        else               rgb = 24'h000020;   // azul casi negro
    end
endmodule
