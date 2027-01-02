---
title: Functions
---

## Declaration

Functions are declared with a return type, name, parameters, and body:

```djinn
i32 sum(i32 a, i32 b) {
    return a + b;
}
```

The return type comes before the function name. Use `void` for functions that don't return a value:

```djinn
void greet() {
    printf("hello!\n");
}
```

## Parameters

Parameters are declared with their type followed by the name:

```djinn
i32 multiply(i32 x, i32 y) {
    return x * y;
}
```

Variadic parameters are supported in `extern` declarations:

```djinn
extern "C" {
    i32 printf(i8* format, ...);
}
```

## Default Arguments

The last parameters of a function can have a default value, used by the calls that leave them out:

```djinn
void log(str text, i32 level = 1) {
    // ...
}

log("started");        // level is 1
log("failed", 3);
```

A default can use the parameters before it and call any function. It is computed at each call that needs it:

```djinn
static async task<i64> print(i8* message, i64 length = strlen(message)) {
    // ...
}
```

Only the calls that leave an argument out run its default, so a default with side effects does not make the function
itself impure. To evaluate such a call at compile time, the function and its default must be
[`constexpr`](#constexpr-functions).

The compiler makes one overload per number of arguments a call may leave out. Generic functions, constructors, operators,
interface methods, variadic functions and `main` cannot have default arguments yet.

## Return Values

Use `return` to exit a function with a value. Multiple return paths are allowed:

```djinn
i32 absolute(i32 x) {
    if (x < 0) {
        return 0 - x;
    }
    return x;
}
```

## Returning `this`

A method that returns `this` gives its receiver back, so calls can be chained:

```djinn
struct Builder {
    mut i32 total;

    public mut this add(i32 value) {
        this.total = this.total + value;
    }
}

Builder builder = {};
builder.add(1).add(2);
```

The body ends with a `return this;` that is not written (the editor shows it). An early exit says `return this;`, and
any other `return` is error `E2017`. Static and async methods, free functions, interfaces and an `impl` of several types
cannot return `this`.

## Entry Point

Every program needs a `main` function. It can return `i32` or `void`:

```djinn
i32 main() {
    return 0;
}
```

`main` can also be async, by returning `task<i32>` or `task<void>`:

```djinn
task<i32> main() {
    i32 val = await compute();
    return val;
}
```

See [Async/Await](/docs/async/async-await) for details.

## constexpr Functions

A `constexpr` function can be evaluated at compile time when called with constant arguments, or at runtime otherwise:

```djinn
constexpr i32 square(i32 x) {
    return x * x;
}

i32 main() {
    return square(5);  // may be evaluated at compile time
}
```

## consteval Functions

A `consteval` function **must** be evaluated at compile time. Calling it with non-constant arguments is a compile error:

```djinn
consteval i32 hash_seed(i32 x) {
    return x * 31 + 7;
}
```

See [Compile-Time Evaluation](/docs/advanced) for full details.
