# Parameterized Counter — Specification

## 1. Reset

- **Reset type:** Asynchronous, active-low reset.
- **Reset signal:** `rst_n`.
- **Reset value:** `count = '0`.

**Reason:** An asynchronous reset can force the counter into a known state immediately, without waiting for a clock edge. Resetting to zero gives the counter a clear, predictable starting point for both up-counting and down-counting.

Reset assertion is asynchronous. Reset deassertion must be synchronized to the counter clock in the surrounding reset architecture to avoid recovery/removal timing problems.

## 2. Priority

The full priority order is:

1. **Reset (`rst_n = 0`)**
2. **Load (`load = 1`)**
3. **Count enable (`en = 1`)**
4. **Hold the current count**

The three requested cases are:

| `load` | `en` | Behaviour |
|---:|---:|---|
| 1 | 0 | Load `load_data` into `count`. |
| 1 | 1 | Load `load_data`; load takes priority over enable. |
| 0 | 0 | Hold the current count. |

If `rst_n = 0`, reset overrides all other controls and `count` becomes zero, regardless of `load` or `en`.

When `load = 0` and `en = 1`, the counter counts in the direction selected by `up`.

## 3. Wrap or saturate?

**Choice: Wrap-around counting.**

- Counting up from the maximum value (`2**WIDTH - 1`) wraps to zero.
- Counting down from zero wraps to the maximum value (`2**WIDTH - 1`).

For an 8-bit counter:

```text
Up:    253 → 254 → 255 → 0   → 1
Down:    2 →   1 →   0 → 255 → 254
```

**Justification:** A timer or periodic event generator often needs to repeat after reaching its terminal value. Wrap-around naturally supports this behaviour. A saturating counter is more suitable for applications such as a volume control, where reaching the minimum or maximum should stop further movement.

## 4. `tc` definition

`tc` is the combinational terminal-count indication. It is asserted only when counting is enabled and the current count is at the terminal value for the selected direction.

Let:

```text
MAX = 2**WIDTH - 1
```

Then:

```systemverilog
assign tc = en && ((up && (count == MAX)) ||
                   (!up && (count == '0)));
```

Equivalently:

\[
tc = en \land
\left[
(up \land count = MAX)
\lor
(\neg up \land count = 0)
\right]
\]

Therefore:

- Up-counting: `tc = 1` when `en = 1` and `count == MAX`.
- Down-counting: `tc = 1` when `en = 1` and `count == 0`.
- `en = 0`: `tc = 0`, even if the count is at a terminal value.
- `load = 1`: the sequential priority logic performs a load rather than a count. `tc` is still defined by the formula above; it is not masked by `load`.

## 5. `tc` timing

**Choice: Combinational `tc`, derived from the current `count`, `en`, and `up`.**

This means `tc` is high during the cycle in which the counter is at its terminal value and counting is enabled. It is not delayed by an additional register.

For an 8-bit up-counter with `en = 1` and `up = 1`:

```text
Clock edge:    E0      E1      E2      E3      E4
Count:         253     254     255       0       1
tc:              0       0       1       0       0
                         terminal
```

The important alignment is:

- After `E2`, `count` is 255, so combinational `tc` becomes 1 during the cycle before `E3`.
- At `E3`, the counter wraps from 255 to 0.
- After `E3`, `tc` becomes 0 because the current count is now 0 and the counter is counting up.

A registered `tc` would add a clocked stage if implemented as a register of the terminal comparison. It would become high after the edge that updates the count to 255, and remain high during the following cycle; depending on the consumer's sampling convention, registering a terminal event can make the pulse appear one cycle later than the combinational indication. This specification therefore uses the combinational definition above.

## 6. `WIDTH` range

- **Minimum legal `WIDTH`:** 1.
- **Legal range:** `WIDTH >= 1` (subject to the implementation's supported maximum width).

`WIDTH = 1` is valid for this counter. It represents a one-bit modulo-2 counter:

```text
Up:    0 → 1 → 0 → 1 ...
Down:  1 → 0 → 1 → 0 ...
```

Unlike an ALU, the counter does not need multiple bits to represent distinct operands or operation results. A one-bit counter still has a well-defined maximum (`MAX = 1`), zero, up-count, down-count, and wrap-around behaviour.

## 7. Test scenarios

Sequential tests should check behaviour across multiple clock edges, including control changes between operations.

1. **Reset during counting:** Start counting, assert `rst_n` between clock edges, and check that `count` immediately becomes zero. Deassert reset safely, then check that counting resumes from zero on a subsequent enabled clock edge.

2. **Load while disabled:** Set `load = 1` and `en = 0`, provide a known `load_data`, and check that the next active clock edge loads that value. Then deassert `load` and verify that the count holds while `en = 0`.

3. **Load and enable together:** Set `load = 1` and `en = 1` on the same cycle. Check that `load_data` is loaded and that the counter does not increment or decrement on that edge.

4. **Enable and hold:** Count for several enabled clock edges, deassert `en`, and verify that the count remains unchanged for multiple cycles. Reassert `en` and verify that counting resumes from the held value.

5. **Up-count wrap-around:** Load or otherwise reach the maximum value, enable up-counting, and check the sequence `MAX-1 → MAX → 0 → 1`. Verify that `tc` is high only while `count == MAX` and `en = 1`.

6. **Down-count wrap-around:** Load or otherwise reach zero, enable down-counting, and check the sequence `2 → 1 → 0 → MAX → MAX-1`. Verify that `tc` is high only while `count == 0` and `en = 1`.

7. **Direction change:** Count upward for several cycles, change `up` to zero while enabled, and verify that the next active edge decrements from the current count. Change direction again and verify that the next active edge increments.

8. **Terminal count with enable low:** Reach `MAX` while counting up, then set `en = 0`. Check that the count holds at `MAX` and `tc` is low. Repeat at zero while counting down.

9. **`tc` cycle alignment:** Count upward through 253, 254, 255, and 0 with `en = 1`. Check that combinational `tc` asserts during the cycle where the current count is 255, before the edge that wraps the count to zero, and deasserts after that edge.

10. **Reset priority over controls:** Assert reset while `load = 1` and `en = 1`. Verify that reset wins and the count becomes zero rather than loading or counting.

---

## Summary of selected behaviour

| Item | Specification |
|---|---|
| Reset | Active-low asynchronous |
| Reset value | Zero |
| Control priority | Reset > Load > Enable > Hold |
| Counting | Up or down, selected by `up` |
| Overflow / underflow | Wrap-around |
| `tc` | Combinational terminal indication, qualified by `en` |
| Up terminal condition | `en && up && (count == MAX)` |
| Down terminal condition | `en && !up && (count == 0)` |
| Minimum `WIDTH` | 1 |
| Load behaviour | Load `load_data` on the active clock edge |
