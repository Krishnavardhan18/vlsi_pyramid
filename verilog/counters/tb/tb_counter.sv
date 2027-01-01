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

  // ---------------- Testcases ----------------
  // One task per file in tb/tests. To add test "foo":
  //   1. create tests/test_foo.svh containing: task automatic test_foo();
  //   2. below, add its `include, its name in all_tests, and its case line
  // Every test starts at a negedge just after reset, with
  // count = 0, en = 0, load = 0, up = 1.
  `include "test_reset_during_count.svh"
  `include "test_load_disabled.svh"
  `include "test_load_and_enable.svh"
  `include "test_enable_hold.svh"
  `include "test_up_wrap.svh"
  `include "test_down_wrap.svh"
  `include "test_direction_change.svh"
  `include "test_tc_enable_low.svh"
  `include "test_tc_alignment.svh"
  `include "test_reset_priority.svh"
  `include "test_tc_load_unmasked.svh"
  `include "test_random.svh"

  string all_tests[] = '{
    "reset_during_count",
    "load_disabled",
    "load_and_enable",
    "enable_hold",
    "up_wrap",
    "down_wrap",
    "direction_change",
    "tc_enable_low",
    "tc_alignment",
    "reset_priority",
    "tc_load_unmasked",
    "random"
  };

  task automatic apply_reset();
    rst_n = 0; en = 0; up = 1; load = 0; d = '0;
    repeat (2) @(negedge clk);
    rst_n = 1;
  endtask

  task automatic run_test(input string name);
    int start_checks, start_errors;
    @(negedge clk);                  // let the checker finish the previous test
    start_checks = checks;
    start_errors = errors;
    apply_reset();
    case (name)
      "reset_during_count": test_reset_during_count();
      "load_disabled":      test_load_disabled();
      "load_and_enable":    test_load_and_enable();
      "enable_hold":        test_enable_hold();
      "up_wrap":            test_up_wrap();
      "down_wrap":          test_down_wrap();
      "direction_change":   test_direction_change();
      "tc_enable_low":      test_tc_enable_low();
      "tc_alignment":       test_tc_alignment();
      "reset_priority":     test_reset_priority();
      "tc_load_unmasked":   test_tc_load_unmasked();
      "random":             test_random();
      default: $fatal(1, "Unknown TEST=%s. Run: make list-tests", name);
    endcase
    @(negedge clk);
    $display("[%s] %s: %0d checks, %0d errors", errors == start_errors ? "PASS" : "FAIL",
             name, checks - start_checks, errors - start_errors);
  endtask

  // ---------------- Main ----------------
  initial begin
    string test_name;
    $dumpfile("counter.vcd");
    $dumpvars(0, tb_counter);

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
