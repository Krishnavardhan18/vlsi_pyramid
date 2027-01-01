// Spec scenario 6: 2 -> 1 -> 0 -> MAX -> MAX-1
task automatic test_down_wrap();
  logic [WIDTH-1:0] v;
  up = 0;
  load_value(2);
  en = 1;
  for (int i = 1; i <= 4; i++) begin
    v = 2 - i;
    step(v, v == 0, "down wrap");
  end
endtask
