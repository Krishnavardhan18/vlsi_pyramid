// Spec section 4: tc is not masked by load
task automatic test_tc_load_unmasked();
  load_value(MAX);
  en = 1; load = 1; d = 1;
  #1 check_tc(1, "tc not masked by load");
endtask
