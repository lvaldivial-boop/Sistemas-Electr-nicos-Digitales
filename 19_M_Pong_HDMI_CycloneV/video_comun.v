// ============================================================
// Temporizacion 640x480 @ 60 Hz
// ============================================================
module video_timing (
    input  wire       clk,
    input  wire       rst_n,
    output reg  [9:0] x,
    output reg  [9:0] y,
    output wire       hs,
    output wire       vs,
    output wire       de
);
    // Horizontal: 640 visibles + 16 FP + 96 sync + 48 BP = 800
    localparam H_VIS = 640, H_FP = 16, H_SYNC = 96, H_TOT = 800;
    // Vertical:   480 visibles + 10 FP + 2 sync + 33 BP = 525
    localparam V_VIS = 480, V_FP = 10, V_SYNC = 2,  V_TOT = 525;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x <= 0; y <= 0;
        end else if (x == H_TOT - 1) begin
            x <= 0;
            y <= (y == V_TOT - 1) ? 10'd0 : y + 10'd1;
        end else begin
            x <= x + 10'd1;
        end
    end

    // Sincronias activas en bajo (estandar para 640x480)
    assign hs = ~((x >= H_VIS + H_FP) && (x < H_VIS + H_FP + H_SYNC));
    assign vs = ~((y >= V_VIS + V_FP) && (y < V_VIS + V_FP + V_SYNC));
    assign de = (x < H_VIS) && (y < V_VIS);
endmodule
// ============================================================
// Configuracion del ADV7513 por I2C (100 kHz)
// Escribe la tabla de registros y la repite cada ~0.7 s, asi
// funciona aunque conectes el cable HDMI despues de encender.
// ============================================================
module adv7513_init (
    input  wire clk50,
    input  wire rst_n,
    inout  wire scl,
    inout  wire sda,
    output reg  done
);
    // Salidas de drenador abierto (el bus tiene pull-ups)
    reg scl_o = 1'b1, sda_o = 1'b1;
    assign scl = scl_o ? 1'bz : 1'b0;
    assign sda = sda_o ? 1'bz : 1'b0;

    // Tick de 400 kHz = 4 fases por bit -> I2C a 100 kHz
    reg  [6:0] div = 0;
    wire       tick = (div == 7'd124);
    always @(posedge clk50) div <= tick ? 7'd0 : div + 7'd1;

    // Tabla {registro, valor}
    localparam N = 16;
    reg [4:0]  idx;
    reg [15:0] rom;
    always @(*) begin
        case (idx)
            0:  rom = 16'hD6C0; // HPD siempre alto (ignora deteccion)
            1:  rom = 16'h4110; // encender
            2:  rom = 16'h9803; // valores fijos requeridos
            3:  rom = 16'h9AE0;
            4:  rom = 16'h9C30;
            5:  rom = 16'h9D61;
            6:  rom = 16'hA2A4;
            7:  rom = 16'hA3A4;
            8:  rom = 16'hE0D0;
            9:  rom = 16'hF900;
            10: rom = 16'h1500; // entrada RGB 4:4:4, 24 bits, syncs separadas
            11: rom = 16'h1630; // salida 4:4:4, 8 bits por color
            12: rom = 16'h1700; // syncs normales, 4:3
            13: rom = 16'h1846; // sin conversion de color
            14: rom = 16'hAF04; // modo DVI (el mas simple)
            default: rom = 16'hBA60; // sin retardo de reloj
        endcase
    end

    localparam S_WAIT = 2'd0, S_START = 2'd1, S_BITS = 2'd2, S_STOP = 2'd3;
    reg [1:0]  st;
    reg [1:0]  ph;
    reg [4:0]  bitn;
    reg [26:0] sh;       // 0x72 + ACK, registro + ACK, valor + ACK
    reg [17:0] wait_cnt;

    always @(posedge clk50 or negedge rst_n) begin
        if (!rst_n) begin
            st <= S_WAIT; ph <= 0; idx <= 0; bitn <= 0; sh <= 0;
            wait_cnt <= 0; done <= 1'b0;
            scl_o <= 1'b1; sda_o <= 1'b1;
        end else if (tick) begin
            case (st)
                S_WAIT: begin
                    scl_o <= 1'b1; sda_o <= 1'b1;
                    wait_cnt <= wait_cnt + 1'b1;
                    if (&wait_cnt) begin
                        idx <= 0; ph <= 0; st <= S_START;
                    end
                end
                S_START: begin
                    case (ph)
                        2'd0: begin sda_o <= 1'b1; scl_o <= 1'b1; end
                        2'd1: sda_o <= 1'b0;   // condicion START
                        2'd2: scl_o <= 1'b0;
                        2'd3: begin
                            sh   <= {8'h72, 1'b1, rom[15:8], 1'b1, rom[7:0], 1'b1};
                            bitn <= 0;
                            st   <= S_BITS;
                        end
                    endcase
                    ph <= ph + 1'b1;
                end
                S_BITS: begin
                    case (ph)
                        2'd0: begin scl_o <= 1'b0; sda_o <= sh[26]; end
                        2'd1: scl_o <= 1'b1;
                        2'd2: scl_o <= 1'b1;
                        2'd3: begin
                            scl_o <= 1'b0;
                            sh    <= {sh[25:0], 1'b1};
                            bitn  <= bitn + 1'b1;
                            if (bitn == 5'd26) st <= S_STOP;
                        end
                    endcase
                    ph <= ph + 1'b1;
                end
                S_STOP: begin
                    case (ph)
                        2'd0: sda_o <= 1'b0;
                        2'd1: scl_o <= 1'b1;
                        2'd2: sda_o <= 1'b1;   // condicion STOP
                        2'd3: begin
                            if (idx == N - 1) begin
                                done <= 1'b1;
                                wait_cnt <= 0;
                                st <= S_WAIT;
                            end else begin
                                idx <= idx + 1'b1;
                                st  <= S_START;
                            end
                        end
                    endcase
                    ph <= ph + 1'b1;
                end
            endcase
        end
    end
endmodule
