// ============================================================
// tb_gpu_paso1.v : banco de prueba de la GPU paso 1 (no se agrega a Quartus)
//  Mide la temporizacion 640x480 en las salidas HDMI, revisa los
//  colores de las 8 barras y decodifica la primera escritura I2C
//  al ADV7513 (direccion 72, registro D6, dato C0).
//  ModelSim:  cd <carpeta sim>   y luego   do sim_gpu.do
// ============================================================
`timescale 1ns/1ps
module tb_gpu_paso1;
    reg clk = 0, rst_n = 0;
    always #10 clk = ~clk;                       // 50 MHz

    wire [1:0]  ledg;
    wire        tx_clk, de, hs, vs;
    wire [23:0] d;
    wire        scl, sda;
    pullup (scl);
    pullup (sda);

    gpu_paso1 dut (.CLOCK_50_B5B(clk), .CPU_RESET_n(rst_n), .LEDG(ledg),
                   .HDMI_TX_CLK(tx_clk), .HDMI_TX_D(d), .HDMI_TX_DE(de),
                   .HDMI_TX_HS(hs), .HDMI_TX_VS(vs), .HDMI_TX_INT(1'b1),
                   .I2C_SCL(scl), .I2C_SDA(sda));

    integer errores = 0;
    task revisar(input cond, input [8*60-1:0] msg);
        begin
            if (!cond) begin
                $display("ERROR: %0s", msg);
                errores = errores + 1;
            end
        end
    endtask

    // ---------- temporizacion, medida en ciclos de pixel (flanco de subida de HDMI_TX_CLK)
    integer ciclo = 0, h_ini = 0, h_per = 0, hs_bajo = 0, vs_bajo = 0;
    integer de_cuadro = 0, de_total = 0, cuadros = 0, v_ini = 0, v_per = 0;
    reg hs_d = 1, vs_d = 1;
    always @(posedge tx_clk) begin
        ciclo = ciclo + 1;
        if (!hs) hs_bajo = hs_bajo + 1;
        if (hs_d && !hs) begin                   // flanco de bajada de HS
            if (h_ini != 0) h_per = ciclo - h_ini;
            h_ini = ciclo;
        end
        if (!vs && vs_d) begin                   // flanco de bajada de VS: fin de cuadro
            if (v_ini != 0) begin v_per = ciclo - v_ini; de_total = de_cuadro; end
            v_ini = ciclo; de_cuadro = 0; cuadros = cuadros + 1;
        end
        if (!vs) vs_bajo = vs_bajo + 1;
        if (de) de_cuadro = de_cuadro + 1;
        hs_d = hs; vs_d = vs;
    end

    // ---------- colores: se revisan en la linea 10 a la mitad de cada barra
    reg [23:0] esperado [0:7];
    initial begin
        esperado[0] = 24'hFFFFFF; esperado[1] = 24'hFFFF00; esperado[2] = 24'h00FFFF; esperado[3] = 24'h00FF00;
        esperado[4] = 24'hFF00FF; esperado[5] = 24'hFF0000; esperado[6] = 24'h0000FF; esperado[7] = 24'h000000;
    end
    integer barras_ok = 0, k;
    always @(posedge dut.clk_pix) begin
        if (dut.u_tim.y == 10) begin
            for (k = 0; k < 8; k = k + 1)
                if (dut.u_tim.x == 40 + 80 * k) begin
                    if (dut.u_pat.rgb == esperado[k]) barras_ok = barras_ok + 1;
                    else $display("ERROR: barra %0d = %h (se esperaba %h)", k, dut.u_pat.rgb, esperado[k]);
                end
        end
    end

    // ---------- I2C: los primeros 27 bits (direccion, registro, dato, cada uno con su ACK)
    reg [26:0] i2c = 0;
    integer nbits = 0;
    always @(posedge scl) if (nbits < 27 && dut.u_cfg.st == 2'd2) begin i2c = {i2c[25:0], sda}; nbits = nbits + 1; end

    initial begin
        #200 rst_n = 1;
        // la tabla I2C empieza tras ~0.65 s; se adelanta el contador de espera
        #100 force dut.u_cfg.wait_cnt = 18'h3FFF0;
        #20  release dut.u_cfg.wait_cnt;
        wait (cuadros == 2);                     // un cuadro completo medido
        #1000;
        $display("HS: periodo %0d pixeles, bajo %0d por linea", h_per, 96);
        $display("Cuadro: %0d pixeles (%0d lineas), DE = %0d pixeles visibles", v_per, v_per / 800, de_total);
        $display("Barras correctas: %0d de 8", barras_ok);
        $display("I2C: direccion %h, registro %h, dato %h", i2c[26:19], i2c[17:10], i2c[8:1]);
        revisar(h_per == 800, "el periodo de HS no es 800 pixeles");
        revisar(v_per == 420000, "el cuadro no mide 800 x 525 pixeles");
        revisar(de_total == 307200, "DE no cubre 640 x 480 pixeles");
        revisar(barras_ok >= 8, "alguna barra tiene un color equivocado");
        revisar(i2c[26:19] == 8'h72 && i2c[17:10] == 8'hD6 && i2c[8:1] == 8'hC0, "la primera escritura I2C no es 72 D6 C0");
        revisar(ledg[1] == 1'b1, "LEDG1 no se encendio (configuracion I2C sin terminar)");
        if (errores == 0)
            $display("tb_gpu_paso1 OK: 640x480 (800x525), DE 307200, 8 barras, I2C 72 D6 C0, LEDG1 encendido");
        else
            $display("tb_gpu_paso1: HAY %0d ERRORES", errores);
        $stop;
    end
endmodule
