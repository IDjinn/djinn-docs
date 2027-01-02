---
title: Async / Await
---

## Overview

Djinn supports async functions and `await` expressions for writing asynchronous code. Under the hood, async functions compile to [LLVM coroutines](https://llvm.org/docs/Coroutines.html) that are
fully optimized by the backend — in many cases resulting in **zero overhead** after inlining and coroutine elision.

```djinn
import std::sys;

task<i32> compute(i32 x) {
    await Task.delay(10);
    return x * 2 + 1;
}

task<i32> main() {
    i32 result = await compute(10);
    printf("result: %d\n", result);  // result: 21
    return 0;
}
```

## Async Functions

A function is async when its return type is written `task<T>` and its body uses `await`. Inside it, `return` takes a
`T`; callers get the `task<T>`. A function that produces no value returns `task<void>`, which can be written `task`.

```djinn
task<i32> fetch_value() {
    await Task.delay(10);
    return 42;
}
```

The `async` keyword is optional. It makes a function async even when it awaits nothing, and it does not replace the
return type: `async task<i32> f()` is the same signature as `task<i32> f()`, while `async i32 f()` is error `E3075`.

| Declaration | Meaning |
|---|---|
| `task<i32> f() { ... await ... }` | Async. "return" takes an i32. |
| `async task<i32> f() { ... }` | Async, with or without an await. |
| `task<i32> f() { return g(); }` | Not async: it has no await, so it only passes on a task it got from elsewhere. Returning an i32 here is an error; add "async" to return a value. |
| `sync i32 f() { ... }` | Never suspends. "await" is error E3061; ".sync" blocks on a task. |
| `i32 f() { ... }` | A plain function. "await" is error E3076. |

### Errors

The error type of a task comes from `throws`. `task<i32> load() throws(NotFound)` gives its callers a
`task<i32, NotFound>`. Writing the second type argument is allowed only when it matches `throws`; otherwise it is error
`E3077`.

```djinn
struct NotFound {
    i32 id;
}

task<i32> load(i32 id) throws(NotFound) {
    await Task.delay(10);
    if (id < 0) {
        throw NotFound { .id = id };
    }
    return id;
}

task<i32> main() {
    return try await load(1) ?: 0;
}
```

### Rules

| Rule | Description |
|---|---|
| Return type | task<T> for any T (task<void> for none). The [LLVM](https://llvm.org/) return type is ptr (the coroutine handle). |
| Parameters | Same as regular functions. All parameter types are supported. |
| Contracts | In "ensure", "result" is the T of the task. |
| Interfaces | An interface declares the method as task<T>; an async method implements it. |
| Where await cannot appear | Constructors, properties, operators and lambdas. |
| main | task<i32> main() or task<void> main() is async, with or without an await. |

## Await Expressions

The `await` keyword suspends the caller until the async function completes, then extracts the return value from the
coroutine promise. It is allowed only inside async functions.

```djinn
i32 result = await some_async_function(args);
```

## Blocking wait: `.sync`

Code that is not async waits for a task with the postfix `.sync`, which blocks the calling thread and runs the event
loop until the task completes (C# `GetAwaiter().GetResult()`).

```djinn
i32 main() {
    return compute(10).sync;
}
```

Inside an async function `.sync` is warning `E6005`: use `await`. `sync` is not a reserved word, so a method may be
called `sync()`.

## `sync` functions

The `sync` modifier states that a function never suspends. `await` inside it is error `E3061`.

```djinn
public sync i32 answer() {
    return compute(10).sync;
}
```

A `public` function that blocks on a task or holds async work has to say so in its signature, with `sync` or a
`task<T>` result (error `E3063`): callers of a library see only that signature.

## Multiple awaits

You can await multiple async calls sequentially:

```djinn
async task<i32> add(i32 a, i32 b) {
    return a + b;
}

async task<i32> square(i32 x) {
    return x * x;
}

task<i32> main() {
    i32 a = await square(3);    // 9
    i32 b = await square(4);    // 16
    i32 sum = await add(a, b);  // 25
    return sum;
}
```

These run one after the other. To run them at the same time and wait for all, start them in a
[`TaskGroup`](/docs/std/tasks):

```djinn
mut TaskGroup group = TaskGroup();
mut TaskHandle<i32> nine = group.start_value(square(3));
mut TaskHandle<i32> sixteen = group.start_value(square(4));
await group.wait_all();
```

## Chaining

Async functions can call and await other async functions, creating chains of coroutines:

```djinn
async task<i32> step1(i32 x) {
    return x + 10;
}

task<i32> step2(i32 x) {
    i32 val = await step1(x);
    return val * 2;
}

task<i32> pipeline(i32 x) {
    i32 val = await step2(x);
    return val + 5;
}

// pipeline(5) -> step2(5) -> step1(5) = 15 -> 30 -> 35
```

## Diagnostics

| Code | Meaning |
|---|---|
| E3061 | "await" in a "sync" function. |
| E3063 | A public function that blocks on or holds async work declares neither "sync" nor task<T>. |
| E3075 | An "async" function that does not return task<T>. |
| E3076 | "await" in a function that does not return task<T>. |
| E3077 | The error type of a task does not come from "throws". |
| E6004 | Warning: an async function never suspends and is compiled as a plain function. |
| E6005 | Warning: ".sync" inside an async function. |

## Async functions that never suspend

An async function only needs a coroutine when it can actually suspend. The compiler checks every async function and
compiles it as a plain synchronous function when its body has no suspension point:

- no `std::builtin::coro.suspend()` or `coro.handle()`, and no runtime async I/O call (`Console`, `Socket`,
  `std::filesystem`, `Task.delay`...);
- no `spawn`;
- every `await` is a direct call to a function that never suspends either. This is decided over the whole call graph,
  so a chain of such functions is converted together.

`await f()` on a converted function becomes an ordinary call: no coroutine frame is allocated and the scheduler is not
involved. The result and the errors of a `throws` function reach the caller exactly as through the task. The compiler
reports warning `E6004` on the function:

```djinn
async task<i32> leaf(i32 x) {  // warning E6004: never suspends, compiled as a synchronous function
    return x + 1;
}

task<i32> middle(i32 x) {      // warning E6004: it only awaits 'leaf'
    i32 value = await leaf(x);
    return value * 2;
}

task<i32> waits(i32 x) {       // stays async: Task.delay suspends
    await Task.delay(10);
    return await leaf(x);    // a direct call
}
```

A function keeps its coroutine, and gets no warning, when the task itself can be observed:

| Case | Why it stays async |
|---|---|
| Recursion | A function that calls itself, directly or through other functions, keeps its frames on the heap. As a plain function each level would use the native stack, so a deep recursion could overflow it. Tail-recursive cycles are the exception, see below. |
| The task is used | `spawn f()`, storing `f()` in a `task<T>`, passing it along or taking a reference to the function all need the coroutine handle. |
| Async `main` | The entry point is always driven by the event loop. |
| Libraries | A function compiled with `--library` keeps the task ABI, so `.djlib` consumers are unaffected. |
| Instance methods, methods of reflected types, generics, functions with an attribute about their symbol (`[Export]`, `[Abi]`) or of your own | They can be reached through reflection, interfaces or exported symbols, so the coroutine ABI is kept. Static methods of types that are not reflected are converted like free functions. |

### Tail-recursive cycles

A recursion is converted when it can run in constant stack: every call from one member of the cycle to another is
`return await g(...)`, so codegen turns it into a guaranteed tail call (LLVM [`musttail`](https://llvm.org/docs/LangRef.html#i-call)) and no level stays on the
stack. The whole cycle is converted or none of it, and only when all of these hold:

- no member suspends (the same rules as above) and every other `await` targets a function that never suspends;
- every call inside the cycle is `return await g(...)` with exactly the same signature: return type, `throws` list and
  parameter types;
- every parameter and the return type is a scalar (integer, float, `char` or `bool`) of at most 64 bits, so every value
  travels in registers: no argument can point into the frame that the tail call replaces, and no result comes back
  through a hidden pointer, which LLVM cannot tail call;
- a `throws` member lists its errors explicitly (not `throws` alone), and each error is a plain struct of at most two
  such scalars without a custom `[Align]`, so the result record also fits in registers;
- no member has a parameter or local that needs a `destroy()` / `Disposable` cleanup, which would have to run after the
  call;
- the cycle has a base case: at least one `return` that does not continue into the cycle.

```djinn
task<bool> is_even(i32 n) {   // converted together with is_odd, no warning
    if (n == 0) {
        return true;
    }
    return await is_odd(n - 1);
}

task<bool> is_odd(i32 n) {
    if (n == 0) {
        return false;
    }
    return await is_even(n - 1);
}

task<i32> depth(i32 n) {      // stays async: the await is not the last thing it does
    if (n == 0) {
        return 0;
    }
    i32 below = await depth(n - 1);
    return below + 1;
}
```

A converted cycle gets no `E6004`: written as plain functions its calls would be ordinary recursion, with no guaranteed
tail calls.
The levels of a converted cycle do not appear in a panic's stack trace, since each tail call replaces its caller's
frame. `is_even(1000000)` runs in about the time of a loop instead of allocating a million coroutine frames.

Converting removes the scheduler round trip of each await, so a converted call runs to completion before any other
ready task, while an await of a coroutine lets ready tasks (for example spawned ones) run first. A `.sync` on a
converted function does not run the event loop either: tasks spawned earlier only run at the next wait on a real
coroutine.

The conversion does not depend on the optimization level: `-O0`, `-O2` and `--run` behave the same. Pass
`--no-async-elision` to keep every `async` function a coroutine (no conversion and no `E6004`).

[`[AsyncElision(mode)]` and `[TailCall(mode)]`](/docs/advanced/attributes) decide it for one function: `on` makes a missed
conversion an error with the reason, `warn` a warning, and `off` keeps the coroutine.

## Tasks returned to a callback

A lambda passed where a `fn` returning nothing is expected may return a task: the task is spawned.

```djinn
task<void> save() { await Task.delay(10); }

void on_click(fn() -> void handler) { handler(); }

on_click(() => save());   // the same as () => { spawn save(); }
```

## Async Main

When `main` is async, the compiler automatically generates:

1. `__djinn_async_main()` — the actual coroutine with your code
2. `main()` — a synchronous wrapper that calls and awaits the async entry point

```djinn
// You write:
task<i32> main() {
    i32 val = await compute(10);
    return val;
}

// Compiler generates (conceptual):
// ptr __djinn_async_main() { ... coroutine body ... }
// i32 main() { hdl = __djinn_async_main(); await hdl; return result; }
```

## Performance

Djinn's async implementation uses [LLVM's native coroutine intrinsics](https://llvm.org/docs/Coroutines.html) (`coro.id`, `coro.begin`, `coro.suspend`, etc.). At optimization level `-O2`, the LLVM backend applies:

| Pass | Effect |
|---|---|
| CoroSplit | Splits each async function into resume/destroy/cleanup sub-functions. |
| CoroElide | Eliminates heap allocation when the coroutine lifetime is contained in the caller (stack promotion). |
| Inlining | Small split functions are inlined into the caller. |
| DCE / Constant Folding | Dead code and constant values are propagated, often reducing async calls to direct computation. |

For simple "compute and return" async functions where the result is immediately awaited, the optimizer can eliminate **all** coroutine overhead — no malloc, no frame, no indirect calls.

## Frame Memory

Coroutines are stackless, as in C++20: the only state that outlives a suspension is the coroutine frame, which holds the
locals that live across an `await`. When CoroElide cannot place the frame in the caller, it comes from
`__djinn_coro_alloc(size)` and goes back through `__djinn_coro_free(frame, size)`. The runtime keeps freed frames in
size classes of 64 bytes (up to 2 KiB, 64 frames per class) and hands them out again, so a program that keeps awaiting
reuses the same few frames instead of calling `malloc` for each call. Larger frames go straight to `malloc`/`free`.

The scheduler itself does not allocate per operation: the ready queue is a ring buffer and the "who is waiting on whom"
state (the continuation of an awaited coroutine and the waiting flag) lives in an open-addressing table keyed by the
coroutine handle. Both grow by doubling, so an `await` costs no allocation once they reach their working size, and there
is no limit on how many coroutines wait at the same time.

## Implementation Details

Each async function generates the following [LLVM IR](https://llvm.org/docs/LangRef.html) structure:

```
entry:
  %promise = alloca <return_type>
  %id      = call token @llvm.coro.id(...)
  %alloc   = call i1 @llvm.coro.alloc(token %id)
  br i1 %alloc, label %coro.alloc, label %coro.begin

coro.alloc:
  %size = call i64 @llvm.coro.size.i64()
  %mem  = call ptr @__djinn_coro_alloc(i64 %size)
  br label %coro.begin

coro.begin:
  %hdl = call ptr @llvm.coro.begin(token %id, ptr %mem)
  ; ... function body ...
  store <result>, ptr %promise
  br label %coro.final

coro.final:
  call i8 @llvm.coro.suspend(token none, i1 true)
  ; switch → cleanup or trap

coro.cleanup:
  %free.mem = call ptr @llvm.coro.free(token %id, ptr %hdl)
  call void @__djinn_coro_free(ptr %free.mem, i64 %size)

coro.suspend:
  call void @llvm.coro.end(ptr %hdl, ...)
  ret ptr %hdl
```

The `await` expression generates:

```
await.loop:
  %done = call i1 @llvm.coro.done(ptr %handle)
  br i1 %done, label %await.ready, label %await.resume

await.resume:
  call void @llvm.coro.resume(ptr %handle)
  br label %await.loop

await.ready:
  %promise = call ptr @llvm.coro.promise(ptr %handle, ...)
  %result  = load <type>, ptr %promise
  call void @llvm.coro.destroy(ptr %handle)
```

Functions are marked with the [`presplitcoroutine`](https://llvm.org/docs/Coroutines.html) attribute so the LLVM coroutine passes can process them.

## task<T>

`task<T, E>` is a core type, so it needs no import. It is the handle of an async computation that produces a `T` or
fails with an `E`; `task<T>` is `task<T, void>`, a task that cannot fail. Await it, block on it with `.sync`, schedule
it with `spawn`, or store it and pass it on.

```djinn
task<i32> pending = compute(10);
i32 value = await pending;
```

### Coroutine Primitives

The low-level `coro` struct in `std::builtin` provides direct access to [LLVM coroutine intrinsics](https://llvm.org/docs/Coroutines.html):

```djinn
import std::builtin;

struct coro {
    static void* handle();     // get current coroutine handle
    static bool done(void* h); // check if coroutine is done
    static void resume(void* h);
    static void destroy(void* h);
    static void suspend();     // suspend current coroutine
}
```

These primitives are used internally by `Socket`, `Console`, and other async APIs to implement cooperative scheduling with the Djinn runtime's event loop.
