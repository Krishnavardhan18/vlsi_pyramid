`timescale 1ns/1ps

module tb_counter #(
  parameter int WIDTH = 8   // overridden by the Makefile (xelab -generic_top)
);

  localparam logic [WIDTH-1:0] MAX = '1;

  logic             clk, rst_n, en, up, load, tc;
  logic [WIDTH-1:0] d, count;

  logic [WIDTH-1:0] exp_count;
  logic             exp_tc;
  int               checks = 0, errors = 0;

  counter #(.WIDTH(WIDTH)) dut (
    .clk(clk), .rst_n(rst_n), .en(en), .up(up),
    .load(load), .d(d), .count(count), .tc(tc)
  );

  initial clk = 0;
  always #5 clk = ~clk;

  // reference model, written from spec sections 1-3
  always @(posedge clk or negedge rst_n)
    if (!rst_n)    exp_count <= '0;
    else if (load) exp_count <= d;
    else if (en)   exp_count <= up ? exp_count + 1'b1 : exp_count - 1'b1;

  // checker: 1 ns after each rising edge
  always @(posedge clk) begin
    #1;
    if (rst_n) begin
        exp_tc = en && ((up && exp_count == '1) || (!up && exp_count == '0));
        // TODO: exp_tc from spec section 4 (with your !load decision)
      checks++;
      if (count !== exp_count || tc !== exp_tc) begin
        errors++;
        $display("FAIL t=%0t en=%b up=%b load=%b d=%0d | count=%0d exp=%0d | tc=%b exp=%b",
                 $time, en, up, load, d, count, exp_count, tc, exp_tc);
      end
    end
  end

  // directed check of count, for moments the clocked checker does not sample
  task automatic check_count(input logic [WIDTH-1:0] expected, input string what);
    checks++;
    if (count !== expected) begin
      errors++;
      $display("FAIL t=%0t %s: count=%0d exp=%0d", $time, what, count, expected);
    end
  endtask

  task automatic check_tc(input logic expected, input string what);
    checks++;
    if (tc !== expected) begin
      errors++;
      $display("FAIL t=%0t %s: tc=%b exp=%b (count=%0d)", $time, what, tc, expected, count);
    end
  endtask

  // wait for one clock edge, then check count and tc
  task automatic step(input logic [WIDTH-1:0] expected, input logic expected_tc, input string what);
    @(posedge clk);
    #1 check_count(expected, what);
    check_tc(expected_tc, what);
  endtask

  // load a start value. Call at a negedge; returns at the next negedge.
  task automatic load_value(input logic [WIDTH-1:0] value);
    load = 1; d = value;
    @(posedge clk);
    #1 check_count(value, "load start value");
    @(negedge clk); load = 0; d = ~value;  // a stuck load would now be visible
  endtask

  initial begin
    logic [WIDTH-1:0] v;   // expected count, wraps like the counter does

    $dumpfile("counter.vcd");
    $dumpvars(0, tb_counter);

    rst_n = 0; en = 0; up = 1; load = 0; d = '0;
    repeat (2) @(negedge clk);
    rst_n = 1;

    // scenario 4: count up 5 cycles, then hold 3 cycles
    @(negedge clk); en = 1; up = 1;
    repeat (5) @(negedge clk);
    en = 0;
    repeat (3) @(negedge clk);

    // scenario 1: reset during counting
    en = 1; up = 1;
    repeat (2) @(posedge clk);
    #3;                               // between edges: clk rose 3 ns ago, falls in 2 ns
    if (count === '0) begin           // reset from 0 would prove nothing
      errors++;
      $display("FAIL t=%0t scenario 1: count is already 0 before reset", $time);
    end
    rst_n = 0;
    #1 check_count('0, "async reset, no clock edge");
    repeat (2) @(posedge clk);
    #1 check_count('0, "reset held with en=1");
    @(negedge clk); rst_n = 1;        // release away from the active edge
    #1 check_count('0, "reset released, before next edge");
    @(posedge clk);
    #1 check_count(1, "first count after reset");
    @(negedge clk);
    en = 0;

    // scenario 2: load while disabled (load does not need en), then hold
    @(negedge clk); load = 1; en = 0; d = '1;
    @(posedge clk);
    #1 check_count('1, "load while disabled");
    @(negedge clk); load = 0; d = '0; // new d must be ignored now
    repeat (3) begin
      @(posedge clk);
      #1 check_count('1, "hold after load");
    end
    @(negedge clk);

    // scenario 3: load and enable at the same time (load takes precedence)
    // count is all ones here, so d must not be 0: counting up would also give 0
    @(negedge clk); load = 1; en = 1; d = 1;
    @(posedge clk);
    #1 check_count(1, "load takes precedence over enable");
    @(negedge clk); load = 0; d = '1;
    for (int i = 1; i <= 3; i++) begin
      @(posedge clk);
      #1 check_count(1 + i, "counting up after load"); // wraps to WIDTH bits
    end

    @(negedge clk); en = 0;
    repeat (3) begin
      @(posedge clk);
      #1 check_count(1 + 3, "hold after counting");
    end
    @(negedge clk);

    // scenario 5: up-count wrap-around, MAX-1 -> MAX -> 0 -> 1
    en = 0; up = 1;
    load_value(MAX - 1);
    en = 1;
    for (int i = 1; i <= 3; i++) begin
      v = MAX - 1 + i;
      step(v, v == MAX, "up wrap");
    end
    @(negedge clk);

    // scenario 6: down-count wrap-around, 2 -> 1 -> 0 -> MAX -> MAX-1
    en = 0; up = 0;
    load_value(2);
    en = 1;
    for (int i = 1; i <= 4; i++) begin
      v = 2 - i;
      step(v, v == 0, "down wrap");
    end
    @(negedge clk);

    // scenario 7: direction change while enabled, up 3, down 2, up 2
    en = 0; up = 1;
    load_value(0);
    v = 0;
    en = 1;
    repeat (3) begin v++; step(v, v == MAX, "direction: up"); end
    @(negedge clk); up = 0;
    repeat (2) begin v--; step(v, v == 0, "direction: up to down"); end
    @(negedge clk); up = 1;
    repeat (2) begin v++; step(v, v == MAX, "direction: down to up"); end
    @(negedge clk);

    // scenario 8: terminal count with enable low, at MAX and then at 0
    en = 0; up = 1;
    load_value(MAX - 1);
    en = 1;
    step(MAX, 1, "reach MAX");
    @(negedge clk); en = 0;
    #1 check_tc(0, "en low at MAX, no clock edge");
    repeat (3) step(MAX, 0, "hold at MAX");
    @(negedge clk);

    up = 0;
    load_value(1);
    en = 1;
    step(0, 1, "reach 0");
    @(negedge clk); en = 0;
    #1 check_tc(0, "en low at 0, no clock edge");
    repeat (3) step(0, 0, "hold at 0");
    @(negedge clk);

    // scenario 9: tc cycle alignment, MAX-2 -> MAX-1 -> MAX -> 0
    // tc must last for the whole MAX cycle: check after its first edge and
    // again 1 ns before the edge that wraps the count
    en = 0; up = 1;
    load_value(MAX - 2);
    en = 1;
    for (int i = 1; i <= 3; i++) begin
      v = MAX - 2 + i;
      step(v, v == MAX, "tc alignment, start of cycle");
      @(negedge clk);
      #4 check_tc(v == MAX, "tc alignment, end of cycle");
    end
    @(posedge clk);
    @(negedge clk);

    // spec section 4: tc is not masked by load
    en = 0; up = 1;
    load_value(MAX);
    en = 1; load = 1; d = 1;
    #1 check_tc(1, "tc not masked by load");
    @(negedge clk);

    // scenario 10: reset priority over load and enable
    // d is not 0, and count starts at 1, so only reset can give 0
    en = 0; load = 0; up = 1;
    load_value(1);
    load = 1; en = 1; d = '1;
    #2 rst_n = 0;                     // between edges
    #1 check_count('0, "reset beats load and en, no clock edge");
    repeat (2) step(0, 0, "reset held with load=1 en=1");
    @(negedge clk); rst_n = 1;
    #1 check_count('0, "reset released with load=1, before next edge");
    @(posedge clk);
    #1 check_count('1, "load works after reset");
    @(negedge clk); load = 0; en = 0;

    // all 10 directed scenarios from spec section 7 are above
    // TODO: random phase (see below)
    // new file will get added with individual testcases from now. You will have only a tb_top

    $display("%0d checks, %0d errors", checks, errors);
    // The Makefile searches the log for these exact strings
    if (errors == 0) $display("TEST PASSED WIDTH=%0d", WIDTH);
    else             $display("TEST FAILED WIDTH=%0d", WIDTH);
    $finish;
  end
endmodule
