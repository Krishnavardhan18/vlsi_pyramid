// Spec scenario 5: MAX-1 -> MAX -> 0 -> 1
task automatic test_up_wrap();
  logic [WIDTH-1:0] v;
  load_value(MAX - 1);
  en = 1;
  for (int i = 1; i <= 3; i++) begin
    v = MAX - 1 + i;
    step(v, v == MAX, "up wrap");
  end
endtask
