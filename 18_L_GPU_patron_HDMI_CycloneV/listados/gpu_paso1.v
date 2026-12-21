// ============================================================
// GPU paso 1 - Patron de colores 640x480 por HDMI
// Placa: Terasic Cyclone V GX Starter Kit (C5G)
// ------------------------------------------------------------
// No necesita Nios II ni archivos extra: el propio hardware
// configura el chip HDMI (ADV7513) por I2C.
//  LEDG0 = parpadea (el reloj de 50 MHz funciona)
//  LEDG1 = encendido cuando el ADV7513 ya fue configurado
//  CPU_RESET_n = reset
// ============================================================

module gpu_paso1 (
    input  wire        CLOCK_50_B5B,
    input  wire        CPU_RESET_n,
    output wire [1:0]  LEDG,
    // HDMI (ADV7513)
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

    // LED de vida: ~1.5 Hz
    reg [24:0] blink = 0;
    always @(posedge clk50) blink <= blink + 1'b1;
    assign LEDG[0] = blink[24];

    // Reloj de pixel: 50 MHz / 2 = 25 MHz
    // (640x480@60 pide 25.175 MHz; casi todos los monitores aceptan 25).
    reg clk_pix = 1'b0;
    always @(posedge clk50) clk_pix <= ~clk_pix;

    // Configuracion del ADV7513
    wire cfg_done;
    adv7513_init u_cfg (
        .clk50 (clk50), .rst_n (rst_n),
        .scl (I2C_SCL), .sda (I2C_SDA),
        .done (cfg_done)
    );
    assign LEDG[1] = cfg_done;

    // Generador de sincronia
    wire [9:0] x, y;
    wire       hs, vs, de;
    video_timing u_tim (
        .clk (clk_pix), .rst_n (rst_n),
        .x (x), .y (y), .hs (hs), .vs (vs), .de (de)
    );

    // "Pixel shader": color de cada pixel
    wire [23:0] rgb;
    pixel_pattern u_pat (
        .clk (clk_pix), .x (x), .y (y), .vs (vs), .rgb (rgb)
    );

    // Salidas registradas para que lleguen alineadas al ADV7513
    reg [23:0] d_r;
    reg        de_r, hs_r, vs_r;
    always @(posedge clk_pix) begin
        d_r  <= de ? rgb : 24'h000000;
        de_r <= de;
        hs_r <= hs;
        vs_r <= vs;
    end

    // El ADV7513 captura en flanco de subida: le damos el reloj
    // invertido para que muestree a mitad del dato.
    assign HDMI_TX_CLK = ~clk_pix;
    assign HDMI_TX_D   = d_r;
    assign HDMI_TX_DE  = de_r;
    assign HDMI_TX_HS  = hs_r;
    assign HDMI_TX_VS  = vs_r;
endmodule
