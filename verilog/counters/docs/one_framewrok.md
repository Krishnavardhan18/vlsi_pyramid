# One main testbench, one file per testcase (counter)

## Context
All 10 spec scenarios sit in one long `initial` block in `tb_counter.sv`. You can't run one
alone, and some depend on the count left by the one before (scenario 1 needs count = 5,
scenario 3 needs all ones). Goal: the testbench holds the shared parts, each testcase is its own
file, and `make sim TEST=<name>` picks one without recompiling.

Chosen: **one task per file, included into the testbench**, plus a random test.

## Layout (under `verilog/counters/`)
```
tb/tb_counter.sv          DUT, clock, reference model, checker, helper tasks, test selection
tb/tests/test_<name>.svh  one task each, named test_<name>
scripts/Makefile          new TEST option
```

| Test name | Source |
|---|---|
| `reset_during_count` | scenario 1 |
| `load_disabled` | scenario 2 |
| `load_and_enable` | scenario 3 |
| `enable_hold` | scenario 4 |
| `up_wrap`, `down_wrap` | scenarios 5, 6 |
| `direction_change` | scenario 7 |
| `tc_enable_low` | scenario 8 |
| `tc_alignment` | scenario 9 |
| `reset_priority` | scenario 10 |
| `tc_load_unmasked` | spec section 4 check |
| `random` | new |

## Flow
`make sim TEST=up_wrap` -> xsim `-testplusarg TEST=up_wrap` -> `$value$plusargs` in the
testbench -> `run_test("up_wrap")` -> reset -> `test_up_wrap()` -> result line.

`TEST` defaults to `all`, which runs every test in one simulation, so `make sim` and
`make regress` still cover everything.

## Changes

### 1. `tb/tb_counter.sv`
- Keep the DUT, clock, model, checker, `check_count`, `check_tc`, `step` and `load_value`.
  Delete the finished `exp_tc` TODO.
- Add `apply_reset()`: idle controls, 2 cycles of reset, release at a negedge.
- **Rule for every test:** it starts at a negedge, just after reset, with `count = 0`,
  `en = 0`, `load = 0`, `up = 1`. So tests are independent and can run in any order.
- `` `include `` each test file inside the module, so tests use the signals and helpers directly.
- Add `run_test(name)`: wait for a negedge (avoids racing the checker), call `apply_reset`, pick the
  task with a `case`, then print `[PASS] name` or `[FAIL] name` with that test's check and error counts.
  An unknown name calls `$fatal`, so a typo can't look like a pass.
- Replace the long `initial` block: read `TEST`, run that test or loop over the list of all names,
  then print the existing `TEST PASSED/FAILED WIDTH=n` line once (the Makefile searches for it).

### 2. `tb/tests/*.svh`
Move the scenario code over. Only these need changes, to stop relying on the previous test:
- `reset_during_count`: count 3 edges before reset, so count is nonzero even at WIDTH 1 and 2.
- `load_and_enable`: start with `load_value(MAX)`.
- `enable_hold`: use `step` for explicit checks, and add the missing "re-enable and resume" part
  of scenario 4.

`random`: for `NTESTS` cycles, drive random `load`, `en`, `up`, `d` and occasional resets between
edges. `d` is often 0, 1, MAX-1 or MAX so wraps happen at large widths too. The existing model
and checker judge it. Seeded from `SEED` and prints it, so a failure can be repeated. Stops after
20 errors to keep the log readable.

### 3. `scripts/Makefile`
- `TEST ?= all`; add `-testplusarg TEST=$(TEST)` to `XSIM_ARGS`.
- `TEST_DIR` = `tests/` next to `TB_FILE`; pass `-i $(TEST_DIR)` to `xvlog` in both the sim and
  gatesim compile steps.
- Add `$(wildcard $(TEST_DIR)/*.svh)` to both steps' prerequisites, so editing a test recompiles.
- New `make list-tests` target that lists names from the files; update `make help`.

## Adding a test later
1. Create `tb/tests/test_foo.svh` containing `task test_foo(); ... endtask`.
2. In `tb_counter.sv`, add its `` `include ``, its `case` line and its name in the "all" list.

## Verification
Independent simulations run in parallel, at most 4 at once (4 cores).
1. `TEST=all` passes at WIDTH 1, 2, 4, 8, 12, 32 and 64; `make regress` passes.
2. Each test passes alone at WIDTH=8, and changing `TEST` doesn't recompile.
3. `TEST=typo` fails. Touching a test file does recompile.
4. Same `SEED` gives the same random run; a different `SEED` gives a different one.
5. Scratch RTL copies with one deliberate bug each (the 7 from last time, plus synchronous reset,
   load gated by enable, and enable beating load) all fail with `TEST=all`. Also check that the
   matching directed test catches its bug when run alone.

`gatesim` can't be run yet: `synth/` has no `synth.tcl` or `.xdc`. Nothing will be committed.
