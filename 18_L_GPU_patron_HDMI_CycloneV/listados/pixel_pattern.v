// ============================================================
// Patron de prueba
//  Mitad superior: 8 barras de color
//  Mitad inferior: degradado animado
// ============================================================
module pixel_pattern (
    input  wire       clk,
    input  wire [9:0] x,
    input  wire [9:0] y,
    input  wire       vs,
    output reg [23:0] rgb
);
    reg       vs_d  = 1'b1;
    reg [7:0] frame = 8'd0;
    always @(posedge clk) begin
        vs_d <= vs;
        if (vs_d && !vs) frame <= frame + 8'd1; // un cuadro nuevo
    end

    wire [7:0] gx = x[9:2] + frame;
    wire [7:0] gy = y[8:1];

    always @(*) begin
        if (y < 240) begin
            if      (x <  80) rgb = 24'hFFFFFF; // blanco
            else if (x < 160) rgb = 24'hFFFF00; // amarillo
            else if (x < 240) rgb = 24'h00FFFF; // cian
            else if (x < 320) rgb = 24'h00FF00; // verde
            else if (x < 400) rgb = 24'hFF00FF; // magenta
            else if (x < 480) rgb = 24'hFF0000; // rojo
            else if (x < 560) rgb = 24'h0000FF; // azul
            else              rgb = 24'h000000; // negro
        end else begin
            rgb = {gx, gy, gx ^ gy};            // R, G, B
        end
    end
endmodule
