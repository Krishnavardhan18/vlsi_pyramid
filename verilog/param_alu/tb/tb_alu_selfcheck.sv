// Self-checking testbench for alu.v. Expected values come from docs/alu_spec.md,
// computed differently from the RTL so that both cannot share the same mistake.
//
// Stimulus: spec section 9 vectors (WIDTH=8), corner values x all opcodes,
//           random vectors, and every input combination when WIDTH <= EXH_MAX.
// Plusargs: +NTESTS=<n> random vectors, +SEED=<n>, +EXH_MAX=<width>
// Define GATE_SIM to test the synthesized netlist, which has no parameters.
`timescale 1ns/1ps

module tb_alu;
    parameter int WIDTH = 8;
    localparam int SB = $clog2(WIDTH);

    logic [WIDTH-1:0] a, b, y;
    logic [3:0]       op;
    logic             Z, N, C, V;

`ifdef GATE_SIM
    alu dut (.*);
`else
    alu #(.WIDTH(WIDTH)) dut (.*);
`endif

    int tests, errors;
    int op_errors [16];
    string op_name [16] = '{"ADD","SUB","AND","OR","XOR","SLL","SRL","SRA",
                            "SLT","SLTU","RSV_A","RSV_B","RSV_C","RSV_D","RSV_E","RSV_F"};

    // Reference model
    logic [WIDTH-1:0] ey;
    logic             ec, ev;
    task automatic predict();
        logic        [WIDTH:0] u;      // unsigned result with carry bit
        logic signed [WIDTH:0] s;      // exact signed result, one extra bit
        int unsigned           sh;
        u  = '0;
        s  = '0;
        sh = b[SB-1:0];
        ey = '0; ec = 1'b0; ev = 1'b0;
        case (op)
            4'h0: begin
                u = {1'b0, a} + {1'b0, b};
                s = $signed({a[WIDTH-1], a}) + $signed({b[WIDTH-1], b});
                ey = u[WIDTH-1:0]; ec = u[WIDTH];
                ev = s[WIDTH] != s[WIDTH-1];   // does not fit in WIDTH signed bits
            end
            4'h1: begin
                s = $signed({a[WIDTH-1], a}) - $signed({b[WIDTH-1], b});
                ey = s[WIDTH-1:0]; ec = (a >= b);
                ev = s[WIDTH] != s[WIDTH-1];
            end
            4'h2: ey = a & b;
            4'h3: ey = a | b;
            4'h4: ey = a ^ b;
            // Spec 7.3: a shift amount >= WIDTH gives 0 for SLL, SRL and SRA
            4'h5: for (int i = 0; i < WIDTH; i++) ey[i] = (sh < WIDTH && i >= sh)       ? a[i-sh] : 1'b0;
            4'h6: for (int i = 0; i < WIDTH; i++) ey[i] = (sh < WIDTH && i + sh < WIDTH) ? a[i+sh] : 1'b0;
            4'h7: for (int i = 0; i < WIDTH; i++) ey[i] = (sh >= WIDTH) ? 1'b0 :
                                                          (i + sh < WIDTH) ? a[i+sh] : a[WIDTH-1];
            4'h8: ey[0] = $signed(a) < $signed(b);
            4'h9: ey[0] = a < b;
            default: ;
        endcase
    endtask

    task automatic report_mismatch(string what);
        errors++;
        op_errors[op]++;
        if (op_errors[op] <= 5)        // keep the log readable
            $display("MISMATCH %s op=%s a=%h b=%h: got y=%h ZNCV=%b%b%b%b, expected y=%h ZNCV=%b%b%b%b",
                     what, op_name[op], a, b, y, Z, N, C, V,
                     ey, ey == '0, ey[WIDTH-1], ec, ev);
    endtask

    // !== also catches X and Z on the outputs
    task automatic check(input logic [3:0] i_op, input logic [WIDTH-1:0] i_a, i_b);
        op = i_op; a = i_a; b = i_b;
        #10;
        predict();
        tests++;
        if ({y, Z, N, C, V} !== {ey, ey == '0, ey[WIDTH-1], ec, ev}) report_mismatch("model");
    endtask

    // Hand-calculated vector: checks the DUT and the reference model
    task automatic vec(input logic [3:0] i_op, input logic [7:0] i_a, i_b, i_y, input logic [3:0] i_zncv);
        check(i_op, WIDTH'(i_a), WIDTH'(i_b));
        if ({y, Z, N, C, V} !== {WIDTH'(i_y), i_zncv}) report_mismatch("spec-table");
    endtask

    logic [WIDTH-1:0] corner [8];
    logic [WIDTH-1:0] ra, rb;
    int ntests, seed, exh_max;

    initial begin
        if (!$value$plusargs("NTESTS=%d",  ntests))  ntests  = 20000;
        if (!$value$plusargs("SEED=%d",    seed))    seed    = 1;
        if (!$value$plusargs("EXH_MAX=%d", exh_max)) exh_max = 8;
        ra = $urandom(seed);   // seeds the generator; the value is not used

        if (WIDTH == 8) begin
            vec(4'h0, 8'h00, 8'h01, 8'h01, 4'b0000);
            vec(4'h0, 8'h7F, 8'h01, 8'h80, 4'b0101);
            vec(4'h0, 8'hFF, 8'h01, 8'h00, 4'b1010);
            vec(4'h0, 8'h80, 8'h80, 8'h00, 4'b1011);
            vec(4'h1, 8'h00, 8'h01, 8'hFF, 4'b0100);
            vec(4'h1, 8'h80, 8'h01, 8'h7F, 4'b0011);
            vec(4'h1, 8'h37, 8'h37, 8'h00, 4'b1010);
            vec(4'h2, 8'hFF, 8'h0F, 8'h0F, 4'b0000);
            vec(4'h3, 8'h80, 8'h01, 8'h81, 4'b0100);
            vec(4'h4, 8'hFF, 8'hFF, 8'h00, 4'b1000);
            vec(4'h5, 8'h01, 8'h01, 8'h02, 4'b0000);
            vec(4'h6, 8'h80, 8'h01, 8'h40, 4'b0000);
            vec(4'h7, 8'h80, 8'h01, 8'hC0, 4'b0100);
            vec(4'h8, 8'h80, 8'h01, 8'h01, 4'b0000);
            vec(4'h9, 8'h80, 8'h01, 8'h00, 4'b1000);
            vec(4'h8, 8'hFF, 8'h01, 8'h01, 4'b0000);
            vec(4'h9, 8'hFF, 8'h01, 8'h00, 4'b1000);
            vec(4'hA, 8'hFF, 8'h01, 8'h00, 4'b1000);
        end

        // 0, 1, all ones, signed min, signed max, WIDTH-1, WIDTH, WIDTH+1
        corner[0] = '0;
        corner[1] = WIDTH'(1);
        corner[2] = '1;
        corner[3] = WIDTH'(1) << (WIDTH-1);
        corner[4] = ~corner[3];
        corner[5] = WIDTH'(WIDTH-1);
        corner[6] = WIDTH'(WIDTH);
        corner[7] = WIDTH'(WIDTH+1);
        for (int o = 0; o < 16; o++)
            for (int i = 0; i < 8; i++)
                for (int j = 0; j < 8; j++) check(4'(o), corner[i], corner[j]);

        if (WIDTH <= exh_max) begin
            for (int o = 0; o < 16; o++)
                for (int i = 0; i < (1 << WIDTH); i++)
                    for (int j = 0; j < (1 << WIDTH); j++) check(4'(o), WIDTH'(i), WIDTH'(j));
        end

        for (int t = 0; t < ntests; t++) begin
            ra = WIDTH'({$urandom(), $urandom()});
            rb = ($urandom_range(7) == 0) ? ra : WIDTH'({$urandom(), $urandom()});
            check(4'($urandom_range(15)), ra, rb);
        end

        foreach (op_errors[o])
            if (op_errors[o] != 0) $display("  %s: %0d mismatches", op_name[o], op_errors[o]);
        $display("%s WIDTH=%0d tests=%0d errors=%0d seed=%0d",
                 errors == 0 ? "TEST PASSED" : "TEST FAILED", WIDTH, tests, errors, seed);
        $finish;
    end
endmodule
