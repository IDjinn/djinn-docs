---
title: Runtime checks and their removal
description: Index, overflow, division, shift, cast, null and contract checks, and when the compiler removes them.
---

A failed check stops the program with a code, the file and line, and a stack trace. In the IR it is a compare and a branch to a cold block that calls `__djinn_panic`. `--release` keeps every check it cannot [prove unnecessary](#removing-checks), and an `unsafe` block turns none of them off.

## The checks

| Code | Failure | When the check is emitted |
| --- | --- | --- |
| `R10001` | Division or remainder by zero | Every integer `/` and `%`. In a function whose `throws` lists `DivisionByZero`, the error is thrown instead. |
| `R10002` | Shift amount not smaller than the width | Every `<<` and `>>` |
| `R10003` | Float out of the range of the integer type | Float to integer casts |
| `R10004` | A value other than 0 or 1 converted to `bool` | Casts to `bool` |
| `R10005` | Value does not fit the target type | Narrowing integer casts without `w` or `s` |
| `R10006` | Minimum value divided by -1 | Signed `/`, unless saturating (`s`) |
| `R10007`, `R10008` | Integer overflow | `+ - *` and negation, only when [overflow is checked](#integer-overflow) |
| `R10009` | Unwrap of a null nullable | `!` on a `T?` or `T*?` the compiler has not already narrowed |
| `R10010` | Index out of range | Text (`str`, `string`) and inline arrays (`T[N]`): see [Indexing](#indexing) |
| `R10013` | Contract violated | `require`, `ensure`, `invariant` in `check` mode |
| `R10014` | Null cast to a non-null pointer | A cast or conversion of a raw pointer to `T*` |

A constant that is certain to fail is a compile error instead. For example, a constant index outside a text literal or an inline array is `E3057`.

Floating-point arithmetic has no checks: it follows [IEEE 754](/docs/types/numbers#ieee-754).

## Integer overflow

Arithmetic without a suffix **wraps** by default: no check is emitted. It is checked with `--overflow=checked` (or `overflow: "checked"` in `djinn.proj`), and always in the standard library and the core. A suffix fixes one operation: `w` wraps, `s` saturates, `c` throws `Overflow`, `t` stops the program. Checked arithmetic without a suffix throws `Overflow` when the function lists it in `throws`, and panics otherwise. See [Numbers](/docs/types/numbers).

## Indexing

Not every index is checked.

| Indexed value | Check |
| --- | --- |
| Inline array `T[N]` | Always (`R10010`) |
| `str`, `string` | `bounds_check` in their `operator get[]` (`R10010`) |
| `array<T>`, `slice<T>` | `Debug.assert` in `std`, in debug and release builds. A failure stops in the debugger, not with an `R` code. It writes `assertion failed: ...` first, which can be lost when standard output is redirected. |
| `arr<T>` | **None.** `values[i]` reads and writes past the end, in safe code too. Compare `i` with `values.length` when the index is not known to be valid. |
| Pointers (`T*`, `ptr<T>`) | None; indexing them requires `unsafe` |

## Null

Most null safety is decided at compile time: a `T?` or `T*?` must be narrowed (`if (x != null)`, `?.`, `??`, `?:`) before use. A run-time check exists only where the program skips that proof with `!` (`R10009`), or where a raw pointer enters a `T*` with the `non-null-pointers` feature (`R10014`, on by default from language version 0.16). Dereferencing a raw pointer is not checked. The compiler also warns (`W6018`) about a pointer that is null on every path reaching a dereference.

## Contracts

`--contracts=check` (default) traps with `R10013`, `observe` reports and continues, `ignore` evaluates nothing. A library keeps the mode it was built with. See [Contracts](/docs/advanced/contracts).

## Removing checks

Two things remove checks, and they are independent.

### 1. Range analysis in djinnc

With any `-O` above `-O0` (including `--release`), the compiler follows the range of each integer and drops a check it can prove never fails. It also marks proven arithmetic `nsw` / `nuw`, so LLVM can use the fact.

| Proof | Removes |
| --- | --- |
| The result fits the type | Overflow check |
| The divisor is not zero | `R10001` |
| Not the minimum divided by -1 | `R10006` |
| The shift amount is below the width | `R10002` |
| The index is below the smallest possible length | `R10010`, only where it comes from `bounds_check` |

What it can follow:

- Constants, the range of a type (`(u32)a + (u32)b` with two `u8` cannot overflow), masks (`x & 255`), division and shifts.
- Conditions: inside `if (n < 100 && n > -100)` the range of `n` is narrowed.
- Loops: a counter that only counts up, or only down, keeps its starting bound; other variables written by the loop are forgotten.
- Calls, in a whole program only: the ranges a free function receives from every caller and returns. A library has unknown callers, so it is analyzed one function at a time.

It gives up on variables whose address is taken or that receive a method call, on fields, array elements, `volatile` values and unsigned 64-bit values with no known bound. Anything it cannot model keeps the check.

Casts are never removed by this analysis.

### 2. LLVM

After the checks that remain are in the IR, the optimizer removes the ones it can prove, often after inlining, and hoists or merges others. Many index checks disappear here: `box.values[i & 7]` on an inline array of 8 keeps its compare in the IR of `djinnc` and loses it at `-O2`.

### Controlling and verifying

| Option | Effect |
| --- | --- |
| `--no-range-opt` (`range-opt: false`) | Keeps every check of `djinnc`, even when optimizing. LLVM may still remove some. |
| `--verify-ranges` | Keeps the proven checks and stops with `R10012` if one of them would have failed: a compiler bug to report. |
| `--stats` | Prints `range: N checks proven`. |
| `--warn-overflow` | Lists the checked arithmetic that can still panic. |

Removing a check never changes what a correct program does: a check is only dropped when it cannot fail.
