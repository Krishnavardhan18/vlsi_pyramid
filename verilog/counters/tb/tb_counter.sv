`timescale 1ns/1ps

module tb_counter #(
  parameter int WIDTH = 8   // overridden by the Makefile (xelab -generic_top)
);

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

  initial begin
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

    // TODO: remaining scenarios from spec section 7 (done: 1, 4)
    // TODO: random phase (see below)
    // new file will get added with individual testcases from now. You will have only a tb_top

    $display("%0d checks, %0d errors", checks, errors);
    // The Makefile searches the log for these exact strings
    if (errors == 0) $display("TEST PASSED WIDTH=%0d", WIDTH);
    else             $display("TEST FAILED WIDTH=%0d", WIDTH);
    $finish;
  end
endmodule
