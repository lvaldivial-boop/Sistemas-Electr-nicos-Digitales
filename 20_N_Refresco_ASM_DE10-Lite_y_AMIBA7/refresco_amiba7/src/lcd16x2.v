// ============================================================
// Controlador de LCD 16x2 (HD44780) en modo de 4 bits, solo escritura
// (RW a tierra). Reloj de 50 MHz.
//
// Después de la inicialización refresca el LCD sin parar:
//   0x80, 16 caracteres de linea1, 0xC0, 16 caracteres de linea2
// Cada refresco tarda unos 2 ms, así que el texto cambia en cuanto
// cambian linea1/linea2.
// linea1[127:120] es el primer carácter (columna 0).
// ============================================================
module lcd16x2 (
    input  wire         clk,
    input  wire         rst,
    input  wire [127:0] linea1,
    input  wire [127:0] linea2,
    output reg          lcd_rs,
    output reg          lcd_e,
    output reg  [3:0]   lcd_d
);
    // Tiempos en ciclos de 50 MHz
    localparam integer T_ENCENDIDO = 2_500_000;  // 50 ms tras encender
    localparam integer T_SETUP     = 5;          // 100 ns datos antes de E
    localparam integer T_PULSO     = 25;         // 500 ns E en alto
    localparam integer T_HOLD      = 25;         // 500 ns E en bajo
    localparam integer T_CMD       = 2_500;      // 50 us por comando/carácter
    localparam integer T_LARGO     = 250_000;    // 5 ms (init y clear)

    // Secuencia:
    //  0..3  : nibbles de inicialización 3,3,3,2
    //  4..7  : comandos 0x28, 0x0C, 0x06, 0x01
    //  8     : 0x80 (inicio de linea 1)
    //  9..24 : 16 caracteres de linea1
    //  25    : 0xC0 (inicio de linea 2)
    //  26..41: 16 caracteres de linea2
    localparam [5:0] PASO_REFRESCO = 6'd8, ULTIMO = 6'd41;

    localparam [3:0] F_ENC = 4'd0,
                     F_HI_SET = 4'd1, F_HI_E = 4'd2, F_HI_HOLD = 4'd3,
                     F_LO_SET = 4'd4, F_LO_E = 4'd5, F_LO_HOLD = 4'd6,
                     F_ESPERA = 4'd7;

    reg [3:0]  fase;
    reg [5:0]  paso;
    reg [21:0] cnt;
    reg [7:0]  dato_l;   // byte retenido mientras se envían sus dos nibbles

    // ----- Qué se envía en cada paso -----
    reg        rs_p;
    reg [7:0]  dato_p;
    reg        solo_nibble;
    reg [21:0] espera_p;

    function [7:0] car;     // carácter i (0..15) de una línea
        input [127:0] l;
        input [3:0]   i;
        car = l[127 - 8*i -: 8];
    endfunction

    always @* begin
        rs_p = 1'b0; dato_p = 8'h00; solo_nibble = 1'b0; espera_p = T_CMD;
        case (paso)
            6'd0: begin dato_p = 8'h30; solo_nibble = 1'b1; espera_p = T_LARGO; end
            6'd1: begin dato_p = 8'h30; solo_nibble = 1'b1; espera_p = T_LARGO; end
            6'd2: begin dato_p = 8'h30; solo_nibble = 1'b1; espera_p = T_LARGO; end
            6'd3: begin dato_p = 8'h20; solo_nibble = 1'b1; espera_p = T_LARGO; end
            6'd4: dato_p = 8'h28;                          // 4 bits, 2 líneas, 5x8
            6'd5: dato_p = 8'h0C;                          // display on, sin cursor
            6'd6: dato_p = 8'h06;                          // incrementa, sin desplazar
            6'd7: begin dato_p = 8'h01; espera_p = T_LARGO; end  // clear
            6'd8: dato_p = 8'h80;                          // DDRAM 0x00
            6'd25: dato_p = 8'hC0;                         // DDRAM 0x40
            default: begin
                rs_p = 1'b1;
                if (paso <= 6'd24) dato_p = car(linea1, paso - 6'd9);
                else               dato_p = car(linea2, paso - 6'd26);
            end
        endcase
    end

    // ----- Secuenciador -----
    always @(posedge clk) begin
        if (rst) begin
            fase <= F_ENC; paso <= 6'd0; cnt <= 22'd0; dato_l <= 8'h00;
            lcd_e <= 1'b0; lcd_rs <= 1'b0; lcd_d <= 4'h0;
        end else begin
            case (fase)
                F_ENC: begin
                    lcd_e <= 1'b0;
                    if (cnt == T_ENCENDIDO - 1) begin cnt <= 0; fase <= F_HI_SET; end
                    else cnt <= cnt + 1'b1;
                end

                // nibble alto
                F_HI_SET: begin
                    lcd_rs <= rs_p; lcd_d <= dato_p[7:4]; lcd_e <= 1'b0;
                    dato_l <= dato_p;
                    if (cnt == T_SETUP - 1) begin cnt <= 0; fase <= F_HI_E; end
                    else cnt <= cnt + 1'b1;
                end
                F_HI_E: begin
                    lcd_e <= 1'b1;
                    if (cnt == T_PULSO - 1) begin cnt <= 0; fase <= F_HI_HOLD; end
                    else cnt <= cnt + 1'b1;
                end
                F_HI_HOLD: begin
                    lcd_e <= 1'b0;
                    if (cnt == T_HOLD - 1) begin
                        cnt  <= 0;
                        fase <= solo_nibble ? F_ESPERA : F_LO_SET;
                    end else cnt <= cnt + 1'b1;
                end

                // nibble bajo
                F_LO_SET: begin
                    lcd_d <= dato_l[3:0];
                    if (cnt == T_SETUP - 1) begin cnt <= 0; fase <= F_LO_E; end
                    else cnt <= cnt + 1'b1;
                end
                F_LO_E: begin
                    lcd_e <= 1'b1;
                    if (cnt == T_PULSO - 1) begin cnt <= 0; fase <= F_LO_HOLD; end
                    else cnt <= cnt + 1'b1;
                end
                F_LO_HOLD: begin
                    lcd_e <= 1'b0;
                    if (cnt == T_HOLD - 1) begin cnt <= 0; fase <= F_ESPERA; end
                    else cnt <= cnt + 1'b1;
                end

                // tiempo de ejecución del comando y siguiente paso
                F_ESPERA: begin
                    if (cnt == espera_p - 1) begin
                        cnt  <= 0;
                        paso <= (paso == ULTIMO) ? PASO_REFRESCO : paso + 1'b1;
                        fase <= F_HI_SET;
                    end else cnt <= cnt + 1'b1;
                end

                default: begin fase <= F_ENC; cnt <= 0; end
            endcase
        end
    end
endmodule
