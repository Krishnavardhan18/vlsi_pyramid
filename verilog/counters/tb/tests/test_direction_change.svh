// Spec scenario 7: change direction while enabled. Up 3, down 2, up 2
task automatic test_direction_change();
  logic [WIDTH-1:0] v = 0;
  en = 1;
  repeat (3) begin v++; step(v, v == MAX, "up"); end
  @(negedge clk); up = 0;
  repeat (2) begin v--; step(v, v == 0, "up to down"); end
  @(negedge clk); up = 1;
  repeat (2) begin v++; step(v, v == MAX, "down to up"); end
endtask
