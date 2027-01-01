// Spec scenario 8: tc is low when en = 0, at MAX and at 0
task automatic test_tc_enable_low();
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
endtask
