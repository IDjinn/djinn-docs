---
title: Control Flow
---

## If / Else

Conditional branching with `if`, `else if`, and `else`:

```djinn
i32 classify(i32 x) {
    if (x > 10) {
        return 1;
    } else if (x > 3) {
        return 2;
    } else {
        return 3;
    }
}
```

Conditions must be in parentheses. Bodies require braces.

## For Loop

C-style for loops with init, condition, and increment:

```djinn
i32 main() {
    i32 mut sum = 0;
    for (i32 mut i = 0; i < 10; i = i + 1) {
        sum = sum + i;
    }
    return sum;  // 45
}
```

## While Loop

Repeats while the condition is true:

```djinn
i32 main() {
    i32 mut x = 1;
    while (x < 100) {
        x = x * 2;
    }
    return x;  // 128
}
```

## Do-While Loop

Executes the body at least once, then checks the condition:

```djinn
i32 main() {
    i32 mut x = 10;
    do {
        x = x + 1;
    } while (x < 5);
    return x;  // 11 (body runs once even though 10 >= 5)
}
```

## Switch

Match a value against multiple cases:

```djinn
i32 main() {
    i32 x = 2;
    switch (x) {
        case 1:
            return 10;
        case 2:
            return 20;
        case 3:
            return 30;
        default:
            return 0;
    }
}
```

The switch statement has no fall-through, unless [`[AllowFallthrough]`](/docs/advanced/attributes) is written before it. A `case` label with no statements shares the body of the next label, so `case 1: case 2:` runs one body for both values. `break` leaves the switch. The value can be an integer, a payload-less enum, a `str` or a `string`. Text labels are compared with `==`, in order.

```djinn
str kind(i32 n) {
    switch (n) {
        case 1:
        case 2:
            return "small";
        default:
            return "other";
    }
}
```

## Conditional Expression

`condition ? a : b` evaluates only the chosen branch. Both branches have the same type (numbers widen, and a literal takes the type of the other branch):

```djinn
i32 main() {
    i32 x = 7;
    i32 size = x > 5 ? 10 : 1;
    return x > 100 ? 1 : (x > 5 ? 2 : 3);  // 2
}
```

## Switch Expression

`subject switch { pattern => result, ... }` is a switch that produces a value. The subject is evaluated once and the arms are tested in order. A pattern is a value (compared with `==`, so integers, enums, `str` and `string` work), a relation such as `> 100`, or alternatives joined with `or`. An arm can add a `when` guard, and the `_` arm is required:

```djinn
str describe(i32 n) {
    return n switch {
        0 => "zero",
        1 or 2 or 3 => "few",
        > 100 => "many",
        _ when n < 0 => "negative",
        _ => "some"
    };
}
```

## Break and Continue

`break` exits the current loop. `continue` skips to the next iteration:

```djinn
i32 main() {
    i32 mut sum = 0;
    for (i32 mut i = 0; i < 10; i = i + 1) {
        if (i == 5) {
            continue;  // skip 5
        }
        if (i == 8) {
            break;     // stop at 8
        }
        sum = sum + i;
    }
    return sum;  // 0+1+2+3+4+6+7 = 23
}
```
