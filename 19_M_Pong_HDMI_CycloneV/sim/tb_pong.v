// ============================================================
// tb_pong.v : banco de prueba de la logica y el dibujo del Pong (no se agrega a Quartus)
//  Prueba pong_game solo, con un pulso de cuadro rapido (VS) en lugar
//  de la temporizacion completa, para simular cientos de cuadros en poco tiempo.
//  1) Estado inicial: marcador 0 0, pelota en el centro, saque tras 90 cuadros.
//  2) El jugador 2 baja su paleta (KEY0) y devuelve la pelota: rebote y spd_x = 4.
//  3) El jugador 1 no se mueve: la pelota pasa y anota el jugador 2.
//  4) Colores de la red, las paletas, la pelota, el marcador y el fondo.
//  ModelSim:  cd <carpeta sim>   y luego   do sim_pong.do
// ============================================================
`timescale 1ns/1ps
module tb_pong;
    reg        clk = 0, rst_n = 0, vs = 1;
    reg  [3:0] key_n = 4'hF;
    reg  [9:0] x = 0, y = 0;
    wire [23:0] rgb;
    always #20 clk = ~clk;                       // 25 MHz

    pong_game dut (.clk(clk), .rst_n(rst_n), .key_n(key_n), .x(x), .y(y), .vs(vs), .rgb(rgb));

    integer errores = 0, cuadros = 0, k;
    task revisar(input cond, input [8*60-1:0] msg);
        begin
            if (!cond) begin $display("ERROR: %0s", msg); errores = errores + 1; end
        end
    endtask

    // un "cuadro": VS en bajo 2 ciclos y en alto 8
    task cuadro;
        begin
            @(negedge clk) vs = 0;
            repeat (2) @(negedge clk);
            vs = 1;
            repeat (8) @(negedge clk);
            cuadros = cuadros + 1;
        end
    endtask

    task color(input [9:0] px, input [9:0] py, input [23:0] esperado, input [8*20-1:0] nombre);
        begin
            x = px; y = py; #1;
            $display("  (%0d,%0d) %0s = %h", px, py, nombre, rgb);
            revisar(rgb == esperado, "color equivocado");
        end
    endtask

    initial begin
        #100 rst_n = 1;
        // 1) estado inicial
        revisar(dut.score1 == 0 && dut.score2 == 0, "el marcador no empieza en 0 0");
        revisar(dut.bx == 316 && dut.by == 236, "la pelota no empieza en el centro");
        // 2) durante la espera del saque el jugador 2 baja su paleta 16 cuadros
        key_n = 4'b1110;                         // KEY0 presionado
        repeat (3) @(negedge clk);               // dos flip-flops de sincronizacion
        for (k = 0; k < 16; k = k + 1) cuadro;
        key_n = 4'hF;
        repeat (3) @(negedge clk);
        $display("Paleta 2 en y = %0d tras 16 cuadros con KEY0", dut.pad2);
        revisar(dut.pad2 == 304, "la paleta 2 no bajo 96 pixeles");
        for (k = 0; k < 73; k = k + 1) cuadro;   // hasta el cuadro 89: sigue esperando
        revisar(dut.bx == 316, "la pelota salio antes de 1.5 s");
        while (dut.dir_x == 0 && cuadros < 300) cuadro;
        $display("Rebote en la paleta 2 en el cuadro %0d: bx = %0d, spd_x = %0d", cuadros, dut.bx, dut.spd_x);
        revisar(dut.dir_x == 1 && dut.spd_x == 4 && dut.score1 == 0, "no hubo rebote en la paleta 2");
        // 3) la pelota va a la izquierda y el jugador 1 no la alcanza
        while (dut.score2 == 0 && cuadros < 600) cuadro;
        $display("Punto para el jugador 2 en el cuadro %0d: marcador %0d a %0d", cuadros, dut.score1, dut.score2);
        revisar(dut.score1 == 0 && dut.score2 == 1, "el marcador no quedo 0 a 1");
        revisar(dut.bx == 316 && dut.serve_wait == 60, "no hubo saque nuevo con espera de 1 s");
        // 4) colores
        $display("Colores:");
        color(320,   0, 24'h606060, "red");
        color( 25, 220, 24'h00E0FF, "paleta 1");
        color(615, 320, 24'hFF40FF, "paleta 2");
        color(319, 239, 24'hFFFF00, "pelota");
        color(280,  21, 24'hFFFFFF, "marcador 0 (a)");
        color(356,  21, 24'h000020, "marcador 1 (sin a)");
        color(368,  30, 24'hFFFFFF, "marcador 1 (b)");
        color(100, 300, 24'h000020, "fondo");
        if (errores == 0)
            $display("tb_pong OK: saque, paleta, rebote (spd 4), punto 0-1 y colores correctos");
        else
            $display("tb_pong: HAY %0d ERRORES", errores);
        $stop;
    end
endmodule
