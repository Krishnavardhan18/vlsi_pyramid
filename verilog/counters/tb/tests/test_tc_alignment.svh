// Spec scenario 9: MAX-2 -> MAX-1 -> MAX -> 0
// tc must last for the whole MAX cycle: check after its first edge and
// again 1 ns before the edge that wraps the count
task automatic test_tc_alignment();
  logic [WIDTH-1:0] v;
  load_value(MAX - 2);
  en = 1;
  for (int i = 1; i <= 3; i++) begin
    v = MAX - 2 + i;
    step(v, v == MAX, "start of cycle");
    @(negedge clk);
    #4 check_tc(v == MAX, "end of cycle");
  end
endtask
