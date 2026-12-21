// ============================================================
// tb_controlador.v : banco de prueba del controlador de la máquina dispensadora
//  Simula el controlador con dos mecanismos de retardo corto (OK y YA)
//  y comprueba cuatro ventas: 30, 35, 50 y 75 centavos.
//  Cambio esperado: 0, 5, 20 y 45 centavos (0, 1, 4 y 9 níqueles).
//  ModelSim:  cd <carpeta sim>   y luego   do sim_refresco.do
// ============================================================
`timescale 1ns/1ps
module tb_controlador;
    reg        clk = 0, rst = 1, mp = 0;
    reg  [3:0] w = 0;
    wire       sl, sn, ok, ya;
    wire [3:0] sum, cambio;
    wire [2:0] estado;
    always #10 clk = ~clk;                       // 50 MHz

    controlador dut (.clk(clk), .rst(rst), .mp(mp), .w(w), .ok(ok), .ya(ya),
                     .sl(sl), .sn(sn), .sum(sum), .cambio(cambio), .estado(estado));
    mecanismo #(.T(40)) vaso   (.clk(clk), .rst(rst), .req(sl), .listo(ok), .ocupado());
    mecanismo #(.T(10)) cambio_m (.clk(clk), .rst(rst), .req(sn), .listo(ya), .ocupado());

    // cuenta los níqueles entregados (pulsos YA) y las veces que se suelta líquido (OK)
    integer niqueles = 0, servidos = 0, errores = 0;
    always @(posedge clk) begin
        if (ya) niqueles = niqueles + 1;
        if (ok) servidos = servidos + 1;
    end

    localparam [3:0] N = 4'd1, D = 4'd2, Q = 4'd5, H = 4'd10;   // salida del decodificador

    task moneda(input [3:0] valor);
        begin
            @(negedge clk) w = valor; mp = 1;
            @(negedge clk) mp = 0;
            repeat (5) @(negedge clk);
        end
    endtask

    task venta_termina(input integer cents, input integer cambio_esp);
        begin
            wait (estado == 3'd6);               // FIN
            wait (estado == 3'd0);               // de regreso en ESPERA
            @(negedge clk);
            $display("Venta de %0d c: cambio %0d c en %0d niqueles, refresco servido %0d vez, credito final %0d",
                     cents, cambio * 5, niqueles, servidos, sum * 5);
            if (cambio != cambio_esp || niqueles != cambio_esp || servidos != 1 || sum != 0) begin
                $display("ERROR: se esperaba cambio de %0d c", cambio_esp * 5);
                errores = errores + 1;
            end
            niqueles = 0; servidos = 0;
        end
    endtask

    initial begin
        repeat (4) @(negedge clk);
        rst = 0;
        moneda(Q); moneda(N);                    // 25 + 5 = 30
        venta_termina(30, 0);
        moneda(Q); moneda(D);                    // 25 + 10 = 35
        venta_termina(35, 1);
        moneda(H);                               // 50
        venta_termina(50, 4);
        moneda(Q); moneda(H);                    // 25 + 50 = 75, peor caso
        venta_termina(75, 9);
        if (errores == 0)
            $display("tb_controlador OK: 30, 35, 50 y 75 c con cambio de 0, 5, 20 y 45 c");
        else
            $display("tb_controlador: HAY %0d ERRORES", errores);
        $stop;
    end
endmodule
