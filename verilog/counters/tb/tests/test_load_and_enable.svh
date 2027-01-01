// Spec scenario 3: load and enable together, load wins
task automatic test_load_and_enable();
  load_value(MAX);
  // count is MAX, so d must not be 0: counting up would also give 0
  load = 1; en = 1; d = 1;
  @(posedge clk);
  #1 check_count(1, "load takes precedence over enable");
  @(negedge clk); load = 0; d = '1;
  for (int i = 1; i <= 3; i++) begin
    @(posedge clk);
    #1 check_count(1 + i, "counting up after load"); // wraps to WIDTH bits
  end
endtask
