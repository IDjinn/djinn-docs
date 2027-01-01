---
title: Inline Assembly
description: The asm statement, its operands and its limits.
---

`asm` runs instructions of the target in the middle of a function. It is written as the extended `asm` of GCC and Clang, so code from C and C++ can be copied. It needs `unsafe`: nothing checks what the instructions do.

```djinn
unsafe i64 add(i64 left, i64 right) {
    mut i64 sum = left;
    asm("addq %1, %0" : "+r"(sum) : "r"(right) : "cc");
    return sum;
}
```

The three lists after the template are the outputs, the inputs and what else changes:

| Part | Example | Meaning |
| --- | --- | --- |
| Output | `"=r"(x)`, `"+r"(x)` | Written, or read and written. It is a `mut` variable, a field or an element |
| Input | `"r"(x)`, `"i"(4)`, `"0"(x)` | In a register, as a constant, or in the place of output 0 |
| Clobber | `"cc"`, `"memory"`, `"rcx"` | The flags, any memory, a register |

Constraints are those of the target, for example `a`, `b`, `c`, `d`, `S` and `D` for registers of x86. Operands are integers of 8 to 64 bits, floats and pointers. An `"m"` operand is used where it is in memory and takes any type.

In the template `%0` is the first operand, `%b0` its 8-bit name on x86 and `%%` a percent sign. Operands can have names:

```djinn
mut u32 low = 0;
mut u32 high = 0;
asm volatile("rdtsc" : [low] "=a"(low), [high] "=d"(high));
```

The optimizer may remove an `asm` whose outputs nobody uses, or move it. `asm volatile`, and an `asm` without outputs, stay. An `asm` that reads or writes memory that is not an operand needs the clobber `"memory"`.

## Limits

- x86 templates use the AT&T syntax: the source comes first and registers have `%%`.
- The code is for one architecture. Choose it with `if constexpr Arch.X64 { ... }`.
- A wrong instruction is an error of the assembler, which shows the instruction and not the line of your program.
- `asm goto` and `asm` outside a function are not supported, nor is the web target (`E4008`).

To only stop the optimizer, use `compiler_barrier(pointer)` or `value_barrier(x)`, which work on every target.
