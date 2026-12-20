// ============================================================
// Módulos auxiliares
// ============================================================

// ---------- Decodificador V -> W (2 compuertas OR) ----------
// W4 = H, W3 = Q, W2 = H + D, W1 = Q + N
module decodificador (
    input  wire n, d, q, h,
    output wire [3:0] w          // {W4,W3,W2,W1}
);
    assign w[3] = h;
    assign w[2] = q;
    assign w[1] = h | d;
    assign w[0] = q | n;
endmodule

// ---------- Antirrebote + pulso de 1 ciclo ----------
// Botón activo en bajo (KEY de la DE10-Lite). Filtra ~20 ms.
module antirrebote #(parameter N = 1_000_000) (
    input  wire clk,
    input  wire boton_n,
    output reg  nivel,           // nivel limpio (1 = presionado)
    output wire pulso            // 1 ciclo al presionar
);
    reg s0 = 1'b0, s1 = 1'b0;
    reg [19:0] cnt = 20'd0;
    reg nivel_ant = 1'b0;
    initial nivel = 1'b0;

    always @(posedge clk) begin
        s0 <= ~boton_n;
        s1 <= s0;
        if (s1 == nivel) cnt <= 20'd0;
        else if (cnt == N-1) begin nivel <= s1; cnt <= 20'd0; end
        else cnt <= cnt + 20'd1;
        nivel_ant <= nivel;
    end
    assign pulso = nivel & ~nivel_ant;
endmodule

// ---------- Simulador de evento asíncrono ----------
// Representa el mecanismo VASO/LIQ (OK) o el de CAMBIO (YA):
// al ver la solicitud (SL o SN) espera T ciclos y genera un pulso "listo".
// Luego espera a que la solicitud baje antes de aceptar otra.
module mecanismo #(parameter T = 25_000_000) (
    input  wire clk,
    input  wire rst,
    input  wire req,
    output reg  listo,
    output wire ocupado
);
    localparam LIBRE = 2'd0, CUENTA = 2'd1, BAJA = 2'd2;
    reg [1:0]  e = LIBRE;
    reg [27:0] cnt = 28'd0;

    assign ocupado = (e == CUENTA);

    always @(posedge clk) begin
        listo <= 1'b0;
        if (rst) begin
            e <= LIBRE; cnt <= 28'd0;
        end else case (e)
            LIBRE:  if (req) begin cnt <= 28'd0; e <= CUENTA; end
            CUENTA: if (cnt == T-1) begin listo <= 1'b1; e <= BAJA; end
                    else cnt <= cnt + 28'd1;
            BAJA:   if (!req) e <= LIBRE;
            default: e <= LIBRE;
        endcase
    end
endmodule

// ---------- Display de 7 segmentos (activo en bajo) ----------
module hex7seg (
    input  wire [3:0] x,
    input  wire       apagado,
    output reg  [6:0] seg        // {g,f,e,d,c,b,a}
);
    always @* begin
        if (apagado) seg = 7'b1111111;
        else case (x)
            4'h0: seg = 7'b1000000;  4'h1: seg = 7'b1111001;
            4'h2: seg = 7'b0100100;  4'h3: seg = 7'b0110000;
            4'h4: seg = 7'b0011001;  4'h5: seg = 7'b0010010;
            4'h6: seg = 7'b0000010;  4'h7: seg = 7'b1111000;
            4'h8: seg = 7'b0000000;  4'h9: seg = 7'b0010000;
            4'hA: seg = 7'b0001000;  4'hB: seg = 7'b0000011;
            4'hC: seg = 7'b1000110;  4'hD: seg = 7'b0100001;
            4'hE: seg = 7'b0000110;  default: seg = 7'b0001110;
        endcase
    end
endmodule
