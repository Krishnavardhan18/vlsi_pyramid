// Spec scenario 10: reset beats load and enable
// d is not 0, and count starts at 1, so only reset can give 0
task automatic test_reset_priority();
  load_value(1);
  load = 1; en = 1; d = '1;
  #2 rst_n = 0;                     // between edges
  #1 check_count('0, "reset beats load and en, no clock edge");
  repeat (2) step(0, 0, "reset held with load=1 en=1");
  @(negedge clk); rst_n = 1;
  #1 check_count('0, "reset released with load=1, before next edge");
  @(posedge clk);
  #1 check_count('1, "load works after reset");
endtask
