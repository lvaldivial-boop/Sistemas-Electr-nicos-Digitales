// ============================================================
// Máquina dispensadora de refresco en vaso - AMIBA 7 (Spartan-7)
// Versión con el LCD 16x2 del puerto P5. Vivado.
//
// ENTRADAS
//   SW1 = N (5c)   SW2 = D (10c)   SW3 = Q (25c)   SW4 = H (50c)
//   (subir SOLO un switch = la moneda que se inserta)
//   PB2 = MP (insertar la moneda seleccionada)
//   PB1 = reset
//   (los botones de la AMIBA 7 son activos en alto, con pull-down)
//
// SALIDAS
//   LCD línea 1: Deposite 30c / Credito: 25c / Dando cambio... / Sirviendo...
//   LCD línea 2: N5 D10 Q25 H50 / Faltan: 05c / Cambio:  05c / Moneda invalida!
//   Display de 4 dígitos: DP1-DP2 = crédito en centavos,
//                         DP3-DP4 = cambio en centavos
//   LED1 = SL (suelta líquido)   LED2 = SN (suelta níquel)
//   LED3 = OK                    LED4 = YA   (destello de 0.2 s)
//   LED5..LED8 = W1..W4 (salida del decodificador)
//
// OK y YA los generan dos módulos "mecanismo" que simulan
// los subsistemas VASO/LIQ (2 s) y CAMBIO (0.5 s por níquel).
// ============================================================
module amiba7_refresco_top (
    input  wire        CLK50,
    input  wire [4:0]  PB,         // PB[0] = PB1 ... PB[4] = PB5
    input  wire [7:0]  SW,         // SW[0] = SW1 ... SW[7] = SW8
    output wire [7:0]  LED,        // LED[0] = LED1 ... LED[7] = LED8
    output reg  [7:0]  SEG,        // A..G y punto, activos en bajo
    output reg  [3:0]  AN,         // ánodos, activos en bajo
    output wire        LCD_RS,
    output wire        LCD_RW,
    output wire        LCD_E,
    output wire [7:0]  LCD_D
);
    wire clk = CLK50;

    // ---------- Reset y moneda presente ----------
    // antirrebote espera botones activos en bajo: se niegan los PB
    wire rst, rst_p, mp_nivel, mp;
    antirrebote u_rst (.clk(clk), .boton_n(~PB[0]), .nivel(rst),      .pulso(rst_p));
    antirrebote u_mp  (.clk(clk), .boton_n(~PB[1]), .nivel(mp_nivel), .pulso(mp));

    // ---------- Receptor de monedas + decodificador ----------
    reg [3:0] sw_s0, sw_s1;                       // sincronizar switches
    always @(posedge clk) begin sw_s0 <= SW[3:0]; sw_s1 <= sw_s0; end

    wire n = sw_s1[0], d = sw_s1[1], q = sw_s1[2], h = sw_s1[3];
    wire valida = (n + d + q + h) == 1;           // exactamente una moneda
    wire error  = ~valida & (n | d | q | h);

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
    assign LED[0]   = sl;
    assign LED[1]   = sn;
    assign LED[2]   = (t_ok != 0);
    assign LED[3]   = (t_ya != 0);
    assign LED[7:4] = w_dec;

    // ---------- Valores en centavos ----------
    wire [6:0] cred_c  = sum    * 7'd5;                          // 0..75
    wire [6:0] camb_c  = cambio * 7'd5;                          // 0..45
    wire [6:0] falta_c = (sum < 4'd6) ? (7'd30 - cred_c) : 7'd0;

    // ---------- Display de 4 dígitos multiplexado ----------
    // Cada dígito se enciende ~1.3 ms (contador de 18 bits a 50 MHz)
    reg [17:0] mux_cnt = 0;
    always @(posedge clk) mux_cnt <= mux_cnt + 1'b1;
    wire [1:0] dig = mux_cnt[17:16];

    reg  [3:0] valor;
    reg        apagar;
    wire [6:0] seg_dig;                           // {g,f,e,d,c,b,a}, activo en bajo
    hex7seg u_seg (.x(valor), .apagado(apagar), .seg(seg_dig));

    always @* begin
        case (dig)                                // AN[3] = DP1 ... AN[0] = DP4
            2'd3: begin valor = cred_c / 10; apagar = (cred_c < 10); end
            2'd2: begin valor = cred_c % 10; apagar = 1'b0;          end
            2'd1: begin valor = camb_c / 10; apagar = (camb_c < 10); end
            default: begin valor = camb_c % 10; apagar = 1'b0;      end
        endcase
    end

    always @(posedge clk) begin
        AN  <= ~(4'b0001 << dig);
        SEG <= {1'b1, seg_dig};                   // SEG[7] = punto apagado
    end

    // ---------- Textos del LCD ----------
    localparam [2:0] ESPERA = 3'd0, SOLT_N = 3'd3, RESTA = 3'd4,
                     SOLT_L = 3'd5, FIN = 3'd6;

    wire [7:0] cr_d = (cred_c < 10) ? " " : 8'h30 + cred_c / 10;
    wire [7:0] cr_u = 8'h30 + cred_c % 10;
    wire [7:0] ca_d = 8'h30 + camb_c / 10;
    wire [7:0] ca_u = 8'h30 + camb_c % 10;
    wire [7:0] fa_d = 8'h30 + falta_c / 10;
    wire [7:0] fa_u = 8'h30 + falta_c % 10;

    reg [127:0] linea1, linea2;
    always @* begin
        // línea 1: qué está haciendo la máquina
        if (estado == SOLT_N || estado == RESTA)
            linea1 = "Dando cambio... ";
        else if (estado == SOLT_L || estado == FIN)
            linea1 = "Sirviendo...    ";
        else if (sum == 4'd0)
            linea1 = "Deposite 30c    ";
        else
            linea1 = {"Credito: ", cr_d, cr_u, "c    "};

        // línea 2: ayuda, faltante o cambio
        if (error)
            linea2 = "Moneda invalida!";
        else if (estado == ESPERA && sum == 4'd0 && cambio == 4'd0)
            linea2 = "N5 D10 Q25 H50  ";
        else if (estado == ESPERA && sum != 4'd0)
            linea2 = {"Faltan: ", fa_d, fa_u, "c     "};
        else
            linea2 = {"Cambio:  ", ca_d, ca_u, "c    "};
    end

    // ---------- LCD en P5: modo de 4 bits, D0..D3 = 0, RW = 0 ----------
    wire [3:0] lcd_nib;
    lcd16x2 u_lcd (.clk(clk), .rst(rst), .linea1(linea1), .linea2(linea2),
                   .lcd_rs(LCD_RS), .lcd_e(LCD_E), .lcd_d(lcd_nib));
    assign LCD_D  = {lcd_nib, 4'b0000};
    assign LCD_RW = 1'b0;
endmodule
