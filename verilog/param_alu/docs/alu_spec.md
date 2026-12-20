# Parameterized ALU — Specification

## 1. Overview

The Parameterized Arithmetic Logic Unit (ALU) is a combinational digital circuit that performs arithmetic, logical, shift, and comparison operations on two input operands. It receives an operation code (`op`) that determines which operation to execute and produces a result (`y`) along with four status flags (`Z`, `N`, `C`, and `V`). Since the ALU is combinational, its outputs change whenever its inputs change. It does not require a clock or internal registers to store previous results. This makes it suitable for use as an execution unit inside a processor datapath.

## 2. Parameters

| Parameter | Description | Value / Constraint |
|---|---|---|
| `WIDTH` | Operand and result width | Parameterized |
| Minimum WIDTH | Smallest supported width | 2 |
| Maximum WIDTH | Implementation-dependent | Limited by synthesis resources |
| `SHIFT_BITS` | Number of shift-amount bits | `$clog2(WIDTH)` |

**Legal WIDTH:**

`WIDTH >= 2`

Examples:

| WIDTH | SHIFT_BITS |
|---:|---:|
| 2 | 1 |
| 4 | 2 |
| 8 | 3 |
| 12 | 4 |
| 32 | 5 |
| 64 | 6 |

**Illegal parameter handling:**

The RTL must contain an elaboration-time parameter check. If `WIDTH < 2`, elaboration must fail with an informative error instead of generating invalid hardware.

## 3. Ports

| Name | Direction | Width | Description |
|---|---|---|---|
| `a` | Input | `WIDTH` | First operand |
| `b` | Input | `WIDTH` | Second operand |
| `op` | Input | 4 bits | Operation selector |
| `y` | Output | `WIDTH` | ALU result |
| `Z` | Output | 1 bit | Zero flag |
| `N` | Output | 1 bit | Negative flag |
| `C` | Output | 1 bit | Carry flag |
| `V` | Output | 1 bit | Overflow flag |

There is no clock, reset, or enable port because this is a combinational block.

## 4. Opcodes

Proposed 4-bit operation encoding:

| Operation | `op[3:0]` | Description |
|---|---|---|
| ADD | `0000` | Addition |
| SUB | `0001` | Subtraction |
| AND | `0010` | Bitwise AND |
| OR | `0011` | Bitwise OR |
| XOR | `0100` | Bitwise XOR |
| SLL | `0101` | Shift left logical |
| SRL | `0110` | Shift right logical |
| SRA | `0111` | Shift right arithmetic |
| SLT | `1000` | Set less than (signed) |
| SLTU | `1001` | Set less than (unsigned) |

**Unused opcodes:**

`1010` through `1111` are reserved.

Decision for unused opcodes:

- `y = 0`
- `Z = 1`
- `N = 0`
- `C = 0`
- `V = 0`

This provides deterministic outputs rather than allowing unknown or stale values.

## 5. Operations

Let:

- `a` = first operand
- `b` = second operand
- `W` = WIDTH
- `y` = result

All arithmetic results are truncated to `WIDTH` bits.

| Operation | Formula | Description |
|---|---|---|
| ADD | `y = (a + b) mod 2^W` | Adds both operands |
| SUB | `y = (a - b) mod 2^W` | Subtracts b from a |
| AND | `y = a & b` | Bitwise AND |
| OR | `y = a \| b` | Bitwise OR |
| XOR | `y = a ^ b` | Bitwise XOR |
| SLL | `y = a << shamt` | Logical left shift |
| SRL | `y = a >> shamt` | Logical right shift |
| SRA | `y = signed(a) >>> shamt` | Arithmetic right shift |
| SLT | `y = signed(a) < signed(b)` | Signed comparison |
| SLTU | `y = unsigned(a) < unsigned(b)` | Unsigned comparison |

For both comparison operations, the Boolean result is zero-extended to WIDTH bits.

Example, WIDTH = 8:

If the comparison is true:

`y = 0000_0001`

If the comparison is false:

`y = 0000_0000`

## 6. Flags

The ALU generates four status flags based on the current operation and result.

### 6.1 Flag definitions

| Flag | Name | Definition |
|---|---|---|
| Z | Zero | 1 when the result is zero |
| N | Negative | Equal to the MSB of the result |
| C | Carry | Carry-out for addition; no-borrow indicator for subtraction |
| V | Overflow | Indicates signed arithmetic overflow |

Mathematically:

`Z = (y == 0)`

`N = y[WIDTH-1]`

### 6.2 Carry and overflow calculations

**Addition:**

- C = carry-out from the WIDTH-bit addition.
- V = signed overflow.

For addition, overflow occurs when both operands have the same sign but the result has a different sign.

`V_add = ~(a_sign ^ b_sign) & (a_sign ^ y_sign)`

**Subtraction:**

- C = 1 when no unsigned borrow occurs.
- V = signed overflow.

For subtraction, overflow occurs when the operands have different signs and the result's sign differs from the sign of `a`.

`V_sub = (a_sign ^ b_sign) & (a_sign ^ y_sign)`

Here, `a_sign`, `b_sign`, and `y_sign` are the respective sign bits.

### 6.3 Flags for all operations

Our chosen convention:

| Operation | Z | N | C | V |
|---|---|---|---|---|
| ADD | From y | From MSB | Carry-out | Signed overflow |
| SUB | From y | From MSB | No borrow | Signed overflow |
| AND | From y | From MSB | 0 | 0 |
| OR | From y | From MSB | 0 | 0 |
| XOR | From y | From MSB | 0 | 0 |
| SLL | From y | From MSB | 0 | 0 |
| SRL | From y | From MSB | 0 | 0 |
| SRA | From y | From MSB | 0 | 0 |
| SLT | From y | From MSB | 0 | 0 |
| SLTU | From y | From MSB | 0 | 0 |

**Why force C and V to zero?**

These operations do not generate arithmetic carry or signed arithmetic overflow under our chosen flag convention. This also prevents flags from retaining values from a previous operation.

Since the ALU is combinational, it cannot remember previous flags. Every flag must be assigned for every operation.

## 7. Shift Behaviour

### 7.1 Shift-amount width

The shift amount requires:

`SHIFT_BITS = $clog2(WIDTH)`

In SystemVerilog:

```systemverilog
localparam SHIFT_BITS = $clog2(WIDTH);
```

The shift amount is taken from the lower bits of `b`:

```systemverilog
shift_amount = b[SHIFT_BITS-1:0];
```

### 7.2 Masking behaviour

For WIDTH = 8:

```text
b       = 0000_1001 (9)
b[2:0]  = 001      (1)
```

The effective shift amount is 1.

For WIDTH = 12:

```text
b       = 0000_1101 (13)
b[3:0]  = 1101     (13)
```

The effective shift amount is 13, which is greater than WIDTH.

### 7.3 Shift amounts greater than or equal to WIDTH

Our design decision is:

`shift_amount >= WIDTH  =>  y = 0`

For WIDTH = 12:

| Shift amount | SLL | SRL | SRA |
|---:|---|---|---|
| 11 | Normal shift | Normal shift | Sign-filled shift |
| 12 | 0 | 0 | 0 |
| 13 | 0 | 0 | 0 |
| 14 | 0 | 0 | 0 |
| 15 | 0 | 0 | 0 |

This is an explicit design choice for this parameterized ALU.

### 7.4 SRA sign extension

Arithmetic right shift preserves the sign bit.

Example, WIDTH = 8:

```text
a       = 1111_1111
SRA 1   = 1111_1111
```

Another example:

```text
a       = 1000_0000
SRA 1   = 1100_0000
```

The vacated MSB positions are filled with copies of the original sign bit.

For SRL, in contrast, zeros are always inserted.

## 8. Corner Cases

The following cases must be considered during RTL implementation and verification.

1. **WIDTH = 1:** Unsupported because `$clog2(1)` produces zero and the signed representation becomes degenerate.
2. **WIDTH = 2:** Smallest legal ALU width.
3. **Non-power-of-two WIDTH:** For example, WIDTH = 12 requires 4 shift bits, but not every representable shift amount is valid.
4. **Shift amount = WIDTH:** Result must be zero.
5. **Shift amount greater than WIDTH:** Result must be zero.
6. **Shift amount masking:** Only the lower `$clog2(WIDTH)` bits are considered.
7. **Signed versus unsigned comparison:** The same bit patterns can produce different SLT and SLTU results.
8. **Signed minimum value:** For WIDTH = 8, `1000_0000` represents -128.
9. **Signed maximum value:** For WIDTH = 8, `0111_1111` represents +127.
10. **All-ones value:** `1111_1111` represents -1 signed and 255 unsigned.
11. **Addition overflow:** For example, +127 + 1 cannot be represented in signed 8-bit arithmetic.
12. **Subtraction underflow:** For example, 0 - 1 produces `1111_1111`.
13. **Carry versus overflow:** They are different flags and must be calculated independently.
14. **Subtraction carry:** C = 1 means no borrow; C = 0 means borrow occurred.
15. **Zero result:** Z must be asserted whenever all result bits are zero.
16. **Negative result:** N must match the result's MSB, even for logical operations.
17. **Unused opcode:** Must produce deterministic outputs.
18. **Combinational completeness:** Every output and flag must be assigned for every opcode to avoid inferred latches.
19. **Signed division equivalence:** SRA is not always equivalent to signed integer division because rounding behaviour can differ.
20. **No stale flags:** C and V must not retain values from previous arithmetic operations.

## 9. Test Vectors (WIDTH = 8)

These test vectors are calculated by hand using 8-bit arithmetic.

Flag conventions:

- Z = 1 if y is zero.
- N = MSB of y.
- C and V = 0 for non-arithmetic operations.

### 9.1 Arithmetic operations

| op | a | b | y | Z | N | C | V |
|---|---|---|---|---:|---:|---:|---:|
| ADD `0000` | `00000000` | `00000001` | `00000001` | 0 | 0 | 0 | 0 |
| ADD `0000` | `01111111` | `00000001` | `10000000` | 0 | 1 | 0 | 1 |
| ADD `0000` | `11111111` | `00000001` | `00000000` | 1 | 0 | 1 | 0 |
| ADD `0000` | `10000000` | `10000000` | `00000000` | 1 | 0 | 1 | 1 |
| SUB `0001` | `00000000` | `00000001` | `11111111` | 0 | 1 | 0 | 0 |
| SUB `0001` | `10000000` | `00000001` | `01111111` | 0 | 0 | 1 | 1 |
| SUB `0001` | `00110111` | `00110111` | `00000000` | 1 | 0 | 1 | 0 |

### 9.2 Logical operations

| op | a | b | y | Z | N | C | V |
|---|---|---|---|---:|---:|---:|---:|
| AND `0010` | `11111111` | `00001111` | `00001111` | 0 | 0 | 0 | 0 |
| OR `0011` | `10000000` | `00000001` | `10000001` | 0 | 1 | 0 | 0 |
| XOR `0100` | `11111111` | `11111111` | `00000000` | 1 | 0 | 0 | 0 |

### 9.3 Shift operations

| op | a | b | y | Z | N | C | V |
|---|---|---|---|---|---:|---:|---:|
| SLL `0101` | `00000001` | `00000001` | `00000010` | 0 | 0 | 0 | 0 |
| SRL `0110` | `10000000` | `00000001` | `01000000` | 0 | 0 | 0 | 0 |
| SRA `0111` | `10000000` | `00000001` | `11000000` | 0 | 1 | 0 | 0 |

### 9.4 Comparison operations

| op | a | b | y | Z | N | C | V |
|---|---|---|---|---:|---:|---:|---:|
| SLT `1000` | `10000000` | `00000001` | `00000001` | 0 | 0 | 0 | 0 |
| SLTU `1001` | `10000000` | `00000001` | `00000000` | 1 | 0 | 0 | 0 |
| SLT `1000` | `11111111` | `00000001` | `00000001` | 0 | 0 | 0 | 0 |
| SLTU `1001` | `11111111` | `00000001` | `00000000` | 1 | 0 | 0 | 0 |

### 9.5 Unused opcode example

| op | a | b | y | Z | N | C | V |
|---|---|---|---|---:|---:|---:|---:|
| `1010` | `11111111` | `00000001` | `00000000` | 1 | 0 | 0 | 0 |

**Total: 18 test vectors.**

These cover all 10 operations and important arithmetic boundaries.

## 10. Final Design Summary

| Property | Specification |
|---|---|
| Operations | 10 |
| Opcode width | 4 bits |
| Minimum WIDTH | 2 bits |
| Maximum WIDTH | Implementation-dependent |
| Flags | Z, N, C, V |
| Architecture | Combinational |
| Shift-amount width | `$clog2(WIDTH)` |
| Shift masking | Lower shift bits |
| Shift amount >= WIDTH | Result = 0 |
| Signed comparison | SLT |
| Unsigned comparison | SLTU |
| Illegal WIDTH | Elaboration-time error |
| Unused opcodes | Deterministic zero result and flags |

**Supported operations:**

`ADD | SUB | AND | OR | XOR | SLL | SRL | SRA | SLT | SLTU`

**Design note:** This is a custom parameterized ALU specification, not a complete implementation of RISC-V architectural flag behaviour. The opcode assignments, unused-opcode policy, and flag conventions are design choices.