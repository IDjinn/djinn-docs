---
title: Debug
---

## Overview

The `Debug` struct in `std::debug` provides an assertion and a breakpoint.

```djinn
import std::debug;
```

## Methods

| Method | Description |
|---|---|
| `Debug.assert(bool condition, i8* message)` | If `condition` is false, prints the message with the file, line and column of the call, then stops the program. |
| `Debug.pause()` | Triggers a debugger breakpoint (the [`debugtrap` intrinsic](https://llvm.org/docs/LangRef.html#llvm-debugtrap-intrinsic)). Without an attached debugger the program stops. |

`Debug.assert` takes the location of its call from the compiler (the `[Location]` parameter), so the caller passes only
the condition and the message.

After the check, the compiler knows the condition holds: a pointer tested with `Debug.assert(x != null, "...")` is not null
from there on, and the optimizer may use the condition too. Use `Debug.assert` for invariants inside the program,
not to validate input from outside it.

## Example

```djinn
import std::debug;

void main() {
    i32 x = 42;
    Debug.assert(x > 0, "x must be positive");

    Debug.pause();  // break into debugger
}
```
