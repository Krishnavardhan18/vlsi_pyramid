// Spec scenario 2: load works without en, then count holds
task automatic test_load_disabled();
  load = 1; en = 0; d = '1;
  step('1, 0, "load while disabled");
  @(negedge clk); load = 0; d = '0; // new d must be ignored now
  repeat (3) step('1, 0, "hold after load");
endtask
