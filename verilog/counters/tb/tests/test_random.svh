// Random controls, judged by the reference model and clocked checker.
// Repeat a failing run with the same SEED, NTESTS and WIDTH.
task automatic test_random();
  int ntests, seed;
  int start_errors = errors;
  int resets = 0, tc_cycles = 0;

  if (!$value$plusargs("NTESTS=%d", ntests)) ntests = 20000;
  if (!$value$plusargs("SEED=%d", seed))     seed = 1;
  d = $urandom(seed);                // seeds every $urandom call below

  for (int i = 0; i < ntests; i++) begin
    load = ($urandom_range(7) == 0);
    en   = ($urandom_range(3) != 0);
    if ($urandom_range(7) == 0) up = ~up;  // keep a direction for a while

    // half the time pick a value next to a wrap, or wide counters never wrap
    case ($urandom_range(7))
      0: d = 0;
      1: d = 1;
      2: d = MAX - 1;
      3: d = MAX;
      default: repeat ((WIDTH + 31) / 32) d = (d << 32) | $urandom;
    endcase

    if ($urandom_range(63) == 0) begin
      #2 rst_n = 0;                  // between edges
      #1 check_count('0, "random async reset");
      @(negedge clk); rst_n = 1;     // the next edge uses the same controls
      resets++;
    end

    @(negedge clk);
    if (tc) tc_cycles++;
    if (errors - start_errors > 20) begin
      $display("random: stopping early, too many errors");
      break;
    end
  end
  $display("random: SEED=%0d NTESTS=%0d, %0d resets, tc high in %0d cycles",
           seed, ntests, resets, tc_cycles);
endtask
