// ============================================================
// Máquina dispensadora de refresco en vaso - DE10-Lite (MAX 10)
//
// ENTRADAS
//   SW0 = N (5c)   SW1 = D (10c)   SW2 = Q (25c)   SW3 = H (50c)
//   (subir SOLO un switch = la moneda que se inserta)
//   KEY1 = MP (insertar la moneda seleccionada)
//   KEY0 = reset
//
// SALIDAS
//   HEX1-HEX0 : crédito acumulado en centavos (SUM x 5)
//   HEX3      : estado del controlador (0..6)
//   HEX5-HEX4 : cambio devuelto en centavos
//   LEDR0 = SL (suelta líquido)     LEDR1 = SN (suelta níquel)
//   LEDR2 = OK                       LEDR3 = YA   (se ven como destello)
//   LEDR7..4 = W4..W1 (salida del decodificador)
//   LEDR9 = error: más de un switch de moneda arriba
//
// OK y YA los generan dos módulos "mecanismo" que simulan
// los subsistemas VASO/LIQ (2 s) y CAMBIO (0.5 s por níquel).
// ============================================================
module refresco_de10lite (
    input  wire        MAX10_CLK1_50,
    input  wire [1:0]  KEY,
    input  wire [9:0]  SW,
    output wire [9:0]  LEDR,
    output wire [6:0]  HEX0, HEX1, HEX2, HEX3, HEX4, HEX5
);
    wire clk = MAX10_CLK1_50;

    // ---------- Reset y moneda presente ----------
    wire rst, rst_p, mp_nivel, mp;
    antirrebote u_rst (.clk(clk), .boton_n(KEY[0]), .nivel(rst),      .pulso(rst_p));
    antirrebote u_mp  (.clk(clk), .boton_n(KEY[1]), .nivel(mp_nivel), .pulso(mp));

    // ---------- Receptor de monedas + decodificador ----------
    reg [3:0] sw_s0, sw_s1;                       // sincronizar switches
    always @(posedge clk) begin sw_s0 <= SW[3:0]; sw_s1 <= sw_s0; end

    wire n = sw_s1[0], d = sw_s1[1], q = sw_s1[2], h = sw_s1[3];
    wire valida = (n + d + q + h) == 1;           // exactamente una moneda

    wire [3:0] w_dec;
    decodificador u_dec (.n(n), .d(d), .q(q), .h(h), .w(w_dec));
    wire [3:0] w = valida ? w_dec : 4'd0;         // moneda inválida = se ignora

    // ---------- Controlador ----------
    wire sl, sn, ok, ya;
    wire [3:0] sum, cambio;
    wire [2:0] estado;

    controlador u_ctrl (
        .clk(clk), .rst(rst), .mp(mp), .w(w), .ok(ok), .ya(ya),
        .sl(sl), .sn(sn), .sum(sum), .cambio(cambio), .estado(estado)
    );

    // ---------- Subsistemas simulados ----------
    mecanismo #(.T(100_000_000)) u_vaso   (.clk(clk), .rst(rst), .req(sl), .listo(ok), .ocupado());
    mecanismo #(.T(25_000_000))  u_cambio (.clk(clk), .rst(rst), .req(sn), .listo(ya), .ocupado());

    // Estirar OK/YA para que se vean en los LEDs (~0.2 s)
    reg [23:0] t_ok = 0, t_ya = 0;
    always @(posedge clk) begin
        t_ok <= ok ? 24'd10_000_000 : (t_ok != 0 ? t_ok - 1'b1 : 24'd0);
        t_ya <= ya ? 24'd10_000_000 : (t_ya != 0 ? t_ya - 1'b1 : 24'd0);
    end

    // ---------- LEDs ----------
    assign LEDR[0]   = sl;
    assign LEDR[1]   = sn;
    assign LEDR[2]   = (t_ok != 0);
    assign LEDR[3]   = (t_ya != 0);
    assign LEDR[7:4] = w_dec;
    assign LEDR[8]   = mp_nivel;
    assign LEDR[9]   = ~valida & (n | d | q | h);

    // ---------- Displays ----------
    wire [6:0] cred_c = sum    * 7'd5;            // 0..75 centavos
    wire [6:0] camb_c = cambio * 7'd5;            // 0..45 centavos

    hex7seg h0 (.x(cred_c % 10),          .apagado(1'b0),          .seg(HEX0));
    hex7seg h1 (.x(cred_c / 10),          .apagado(cred_c < 10),   .seg(HEX1));
    hex7seg h2 (.x(4'd0),                 .apagado(1'b1),          .seg(HEX2));
    hex7seg h3 (.x({1'b0, estado}),       .apagado(1'b0),          .seg(HEX3));
    hex7seg h4 (.x(camb_c % 10),          .apagado(1'b0),          .seg(HEX4));
    hex7seg h5 (.x(camb_c / 10),          .apagado(camb_c < 10),   .seg(HEX5));
endmodule
