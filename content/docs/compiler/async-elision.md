---
title: Async elision
description: When an async function is compiled as a plain function, when it stays a coroutine, and how to tell.
---

An `async` function is normally compiled as a coroutine: its locals live in a frame on the heap, and each `await` goes through the scheduler. When `djinnc` can show that a function **never suspends**, it compiles it as a plain function instead: no frame, no allocation, and `await f(x)` (or `f(x).sync`) is an ordinary call.

```djinn
async task<i32> one() {
    return 1;
}

task<i32> two() {
    i32 x = await one();
    return x + 1;
}
```

Each of the two gets this warning:

```text
warning[E6004]: this async function never suspends (no await of a suspending call, no I/O, no spawn), so it is compiled as a synchronous function
```

In the IR they are `define i32 @one()` and `define i32 @two()`, with no coroutine intrinsics. The functions of the standard library are converted too, without a warning.

The analysis runs on every build, whatever the optimization level, so `-O0` and `-O2` agree about which functions are coroutines.

## What makes a function suspend

- `spawn`.
- A call to a runtime primitive that suspends (I/O, timers, the event loop).
- An `await` of anything that is not a direct call, such as a stored `task<T>`.
- An `await` of a function that itself suspends. This is computed to a fixed point across the whole program.

## What always stays a coroutine

The coroutine form is kept wherever a caller could tell the difference:

| Case | Why |
| --- | --- |
| Used other than by an immediate `await` or `.sync`: stored, passed, `spawn`ed, taken as a function value | The `task` needs its handle |
| `main` | The entry point runs the event loop for it |
| Instance methods, generic functions, variadic functions, `extern` functions | Not analyzed |
| Functions with any attribute | The attribute may depend on the form |
| Methods of reflected types | Reflection can call them |
| Every function of a `.djlib`, object, static or shared library build, and bodies read from a library interface | Callers the compiler cannot see |
| Recursion, except the tail form below | A coroutine keeps its frames on the heap; a plain recursion would use the native stack |

## Tail recursion

A cycle of functions is converted when every call inside the cycle is `return await g(...)` and all of the following hold:

- the members have the same signature, with integer, float, `char` or `bool` parameters of 64 bits or less;
- the result is such a value too (with `throws`, every error is a struct of at most two such fields);
- no member holds a value that needs `dispose`;
- some `return` leaves the cycle (there is a base case).

The calls become guaranteed tail calls (`musttail`), so the recursion runs in constant stack. These functions get no warning: written without `async`, the same recursion would no longer be guaranteed to run in constant stack.

```djinn
async task<i64> sum(i64 n, i64 total) {
    if (n == 0) {
        return total;
    }
    return await sum(n - 1, total + n);
}
```

## The runtime

A program whose `main` is declared `sync` starts no runtime (no event loop, no worker threads) when nothing it can reach needs one: no coroutine left after elision, no `spawn`, no suspending primitive.

## Turning it off

`--no-async-elision` keeps every `async` function a coroutine. Use it to compare behavior or performance, or while debugging the coroutine form.

This is different from LLVM's `coro-elide` pass, which can remove the frame allocation of a real coroutine after inlining, at `-O1` and up (see [LLVM passes](/docs/compiler/llvm-passes)).
