// Spec scenario 4: count, hold while en = 0, then resume from the held value
task automatic test_enable_hold();
  logic [WIDTH-1:0] v = 0;
  en = 1;
  repeat (5) begin v++; step(v, v == MAX, "count"); end
  @(negedge clk); en = 0;
  repeat (3) step(v, 0, "hold");
  @(negedge clk); en = 1;
  repeat (3) begin v++; step(v, v == MAX, "resume"); end
endtask
