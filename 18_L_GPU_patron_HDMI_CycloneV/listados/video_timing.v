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
