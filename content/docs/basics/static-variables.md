---
title: Static Variables
---

Static variables are global variables declared at the top level of a program. They require the `static` keyword and are immutable by default.

## Declaration

```djinn
static i32 MAX_SIZE = 1024;
static i32 DEFAULT_PORT = 8080;
```

Static variables must have an initializer that can be evaluated at compile time (integer, float, or string literals, and simple constant expressions).

## Mutable Static Variables

Use `mut` to declare a mutable static variable. A mutable static needs the `unsafe` prefix, which marks it as shared state. Reads and writes need no `unsafe` block:

```djinn
unsafe static mut i32 counter = 0;

void increment() {
    counter = counter + 1;
}

i32 main() {
    increment();
    increment();
    increment();
    return counter; // 3
}
```

Without `mut`, assigning to a static variable is error `E3042`. Declaring `static mut` without `unsafe` is a parse error (`E2001`).

## Namespaces

Static variables participate in the namespace system. When declared inside a namespaced file, they are accessible via their qualified name:

```djinn
// in config.djinn
namespace app::config;

static i32 MAX_CONNECTIONS = 100;
```

```djinn
// in main.djinn
import app::config;

i32 main() {
    return app::config::MAX_CONNECTIONS;
}
```

## Usage with Macros

Static variables work naturally with macros:

```djinn
macro log {
    (debug, expression msg) => { trace(msg) }
    (off, expression msg)   => void
}

unsafe static mut i32 log_count = 0;

void trace(i32 val) {
    log_count = log_count + val;
}

i32 main() {
    log(debug, 10);
    log(off, 99);
    return log_count; // 10
}
```

## constexpr structs and arrays as static data

A `constexpr` struct (declared `constexpr struct`) or array whose parts can all be built at compile time is emitted as constant data in the binary, with no code run at startup. Text fields (`str`, `string`) must be string literals, and nested arrays and structs are allowed:

```djinn
constexpr struct Info {
    str name;
    str[] tags;
    i32 level;
}

constexpr Info info = { .name = "djinn", .tags = ["fast", "small"], .level = 3 };
constexpr str[] names = ["a", "b", "c"];
```

A text field that is not a literal is an error, as is a struct not built with a brace initializer.

## Comparison with constexpr

| Feature | `static` | `constexpr` |
|---------|----------|-------------|
| Mutable | Yes (with `mut`) | No |
| Runtime access | Yes ([LLVM global](https://llvm.org/docs/LangRef.html#global-variables)) | Inlined at compile time |
| Address-takeable | Yes | No |
| Use case | Global state, counters | Constants, config values |

Use `constexpr` for values that never change and benefit from inlining. Use `static` for global state that functions need to read and write.
