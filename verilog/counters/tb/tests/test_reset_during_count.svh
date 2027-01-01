// Spec scenario 1: reset during counting
task automatic test_reset_during_count();
  en = 1;
  repeat (3) @(posedge clk);
  #3;                               // between edges: clk rose 3 ns ago, falls in 2 ns
  if (count === '0) begin           // reset from 0 would prove nothing
    errors++;
    $display("FAIL t=%0t count is already 0 before reset", $time);
  end
  rst_n = 0;
  #1 check_count('0, "async reset, no clock edge");
  repeat (2) step(0, 0, "reset held with en=1");
  @(negedge clk); rst_n = 1;        // release away from the active edge
  #1 check_count('0, "reset released, before next edge");
  @(posedge clk);
  #1 check_count(1, "first count after reset");
endtask
