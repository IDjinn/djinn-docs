---
title: Refinement Types
---

A refinement type is a number with a condition. It has the representation of its base type, and a value of it can only
be built by checking the condition.

```djinn
import std::types;

struct Positive : u32 where value > 0;
struct Ratio : f64 where value >= 0.0 && value <= 1.0;

Positive checked(u32 raw) throws(ContractViolation) {
    return try (Positive)raw;
}

i32 main() {
    Positive one = 1;                           // a constant, checked while compiling
    Positive other = try (Positive)0u ?: one;   // result<Positive, ContractViolation>
    Positive trusted = (Positive!)other;        // the value; traps with R10013 if the predicate fails
    return (i32)(one + other + trusted);
}
```

The base is an integer or a float. `bool`, `char`, enums, `bf16` and other refinements cannot be refined (`E3086`). The
predicate is a `bool` expression over `value`. The declaration has no body and no type parameters: to state a condition
over several fields, use a struct with an [`invariant`](/docs/advanced/contracts#invariant).

## Building a value

| Form | `check` (default) | `observe` | `ignore` |
|---|---|---|---|
| `(Name)x`, a `result<Name, ContractViolation>` | `Error` when it fails | reports, `Ok` | `Ok`, nothing evaluated |
| `(Name!)x`, a `Name` | traps with `R10013` | reports, goes on | nothing evaluated |
| a constant: `Name n = 5;`, `(Name!)5` | error `E3087` | warning `W6011` | warning `W6011` |

Only a constant converts without a cast. Any other value is `E3088`, even when you know it satisfies the predicate:

```djinn
Positive wrong(u32 raw) {
    return raw;                 // E3088
}

Positive right(u32 raw) {
    return (Positive!)raw;
}
```

The operand of a construction must widen to the base (`E3091`), so a value is never truncated before it is checked:
cast it to the base type first.

### Handling the result

`(Name)x` needs `std::types` imported where the type is declared (`E3089`). Test the result with `is`, or consume it
with `try`:

```djinn
i32 classify(u32 raw) {
    result<Positive, ContractViolation> made = (Positive)raw;
    if (made is result::Ok ok) {
        return (i32)(u32)ok;
    }
    return 0;
}

Positive or_one(u32 raw) {
    return try (Positive)raw ?: 1;          // a fallback
}

Positive strict(u32 raw) throws(ContractViolation) {
    return try (Positive)raw;               // the error is thrown
}
```

`try` accepts any `result<T, E>`, not only the one of a construction.

## Using a value

A refinement converts to its base implicitly and has the methods of its base. Operators yield the base, because the
result of an operation has not been checked:

```djinn
Positive a = 2;
Positive b = 3;
u32 sum = a + b;
Positive total = (Positive!)(a + b);
```

A refined value is not changed in place: `++`, `--` and atomic arithmetic are `E3093`, and a compound assignment such
as `+=` is `E3088`. Assign a checked value.

In generics, `Positive` is a type argument of its own. Arithmetic on a `T` bound to it yields `u32`, so a generic that
returns `a + b` as `T` does not accept it.

## What the compiler refuses

| Situation | Error |
|---|---|
| A local, field, `{}` or `new` that starts at zero when the predicate rejects zero | `E3092` |
| A foreign function that returns a refinement or writes one through a pointer | `E3094` |
| Reading memory as or from a refinement through a pointer cast outside `unsafe` | `E3052` |
| Converting arrays, slices or pointers into or from arrays of a refinement | `E3054` |
| A union such as `optional<Positive>` built from anything but its payload or a variant, or a union read as a refinement | `E3054` |
| A refinement as a constant template parameter or a SIMD lane | `E3078`, `E3085` |

## Limits of the guarantee

- The [contracts mode](/docs/advanced/contracts#contract-modes) is that of the file that declares the type, so a library
  keeps the mode it was built with. Under `observe` or `ignore` **nothing guarantees the predicate holds**. In every
  mode the predicate is never turned into an optimizer assumption.
- Raw memory typed by a generic parameter is not checked inside the generic instance: a container that hands out zeroed
  or reinterpreted storage as `T` is responsible for it.
- `unsafe` code can write any bytes anywhere.
- The web target has no `result` yet, so there only `(Name!)x` and constants are available.
