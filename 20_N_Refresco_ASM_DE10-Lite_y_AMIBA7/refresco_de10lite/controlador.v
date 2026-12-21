// ============================================================
// Controlador de máquina dispensadora de refresco (Figura 35)
// Unidad = níquel (5 centavos). Precio = 30 c = 6 níqueles.
//
//   espera MP -> SUM = SUM + W -> SUM>=6 ? (no: vuelve a esperar)
//   SUM==6 ? sí -> SL (suelta líquido, espera OK)
//            no -> SN (suelta níquel, espera YA), SUM = SUM-1, repite
// ============================================================
module controlador (
    input  wire       clk,
    input  wire       rst,      // reset síncrono, activo en alto
    input  wire       mp,       // pulso de 1 ciclo: moneda presente
    input  wire [3:0] w,        // valor de la moneda en níqueles (W4..W1)
    input  wire       ok,       // vaso y líquido terminaron
    input  wire       ya,       // cambio entregó el níquel
    output reg        sl,       // suelta líquido
    output reg        sn,       // suelta níquel
    output reg  [3:0] sum,      // crédito acumulado (níqueles)
    output reg  [3:0] cambio,   // níqueles devueltos en la última venta
    output reg  [2:0] estado
);
    localparam ESPERA  = 3'd0,  // espera MP
               SUMA    = 3'd1,  // SUM = SUM + W
               COMP    = 3'd2,  // SUM >= 6 ? / SUM == 6 ?
               SOLT_N  = 3'd3,  // SN = 1, espera YA
               RESTA   = 3'd4,  // SUM = SUM - 1
               SOLT_L  = 3'd5,  // SL = 1, espera OK
               FIN     = 3'd6;  // SUM = 0, regresa

    localparam [3:0] PRECIO = 4'd6;

    reg [3:0] w_reg;

    always @(posedge clk) begin
        if (rst) begin
            estado <= ESPERA;
            sum    <= 4'd0;
            cambio <= 4'd0;
            w_reg  <= 4'd0;
            sl     <= 1'b0;
            sn     <= 1'b0;
        end else begin
            case (estado)
                ESPERA: begin
                    sl <= 1'b0; sn <= 1'b0;
                    if (mp && w != 4'd0) begin
                        w_reg  <= w;
                        estado <= SUMA;
                    end
                end

                SUMA: begin
                    sum    <= sum + w_reg;   // máx 5 + 10 = 15, cabe en 4 bits
                    estado <= COMP;
                end

                COMP: begin
                    if (sum < PRECIO)        estado <= ESPERA;   // SUM>=6 falso
                    else if (sum == PRECIO)  begin sl <= 1'b1; estado <= SOLT_L; end
                    else begin                                   // SUM > 6: dar cambio
                        sn     <= 1'b1;
                        estado <= SOLT_N;
                    end
                end

                SOLT_N: begin                // mantiene SN hasta que llega YA
                    if (ya) begin
                        sn     <= 1'b0;
                        estado <= RESTA;
                    end
                end

                RESTA: begin
                    sum    <= sum - 4'd1;
                    cambio <= cambio + 4'd1;
                    estado <= COMP;
                end

                SOLT_L: begin                // mantiene SL hasta que llega OK
                    if (ok) begin
                        sl     <= 1'b0;
                        estado <= FIN;
                    end
                end

                FIN: begin
                    sum    <= 4'd0;
                    estado <= ESPERA;
                end

                default: estado <= ESPERA;
            endcase

            // al iniciar una nueva venta (primera moneda) se limpia el contador de cambio
            if (estado == ESPERA && mp && w != 4'd0 && sum == 4'd0)
                cambio <= 4'd0;
        end
    end
endmodule
