---
title: Get Started
description: What Djinn is, and the order in which to learn it.
---

Djinn is a compiled, statically typed language with a familiar C-like syntax. It compiles to native code through [LLVM](https://llvm.org/), has no garbage collector and no hidden runtime cost, and the compiler itself is written in Djinn.

## Why Djinn?

- **Fast** — Direct [LLVM IR](https://llvm.org/docs/LangRef.html) code generation with the usual `-O1`..`-O3` pipeline, attributes that map to [LLVM attributes](https://llvm.org/docs/LangRef.html#function-attributes), and a range analysis that feeds the optimizer.
- **Memory safe without a GC** — Immutable by default, move semantics, `Disposable` cleanup at the end of scope, a borrow checker and bounds-checked strings and arrays. Raw pointers need `unsafe`.
- **Async built in** — A function that returns `task<T>` and awaits becomes an [LLVM coroutine](https://llvm.org/docs/Coroutines.html) driven by the runtime's event loop; the `async` keyword is optional.
- **Errors are values** — `throws`, `try` and `switch` return plain values. There is no unwinding.
- **Compile-time programming** — `constexpr`, `consteval`, hygienic macros and reflection that costs nothing when unused.
- **C interop** — Call C libraries through `extern "C"` blocks.
- **Great tooling** — A language server, a built-in test runner, a JIT mode and a Compiler Explorer integration.

## Hello World!

```djinn
import std::sys;

void main() {
    Console.printf("Hello world!\n");
}
```

Build it with `djinnc hello.djinn -o hello --std`.

## How to read these docs

The sidebar follows a learning path. Read it top to bottom the first time; each section only relies on the ones before it.

1. **Start here** — [install the compiler](/docs/installation) and take the [quick tour](/docs/tour).
2. **Learn the language** — [Basics](/docs/basics) (variables, functions, control flow, error handling, namespaces) and [Types](/docs/types) (numbers, structs, enums, interfaces, generics, nullable types, ownership).
3. **Going further** — [Async](/docs/async/async-await) and [Advanced](/docs/advanced) topics: compile-time evaluation, pattern matching, operators, macros, attributes, contracts, reflection, FFI, libraries and the [UI framework](/docs/advanced/ui).
4. **Standard library** — [overview](/docs/std) and one page per module.
5. **Tooling** — the [compiler](/docs/tooling/compiler), the [test runner](/docs/tooling/testing) and the [language server](/docs/tooling/language-server).

<Cards>
  <Card title="Installation" href="/docs/installation" />
  <Card title="Quick Tour" href="/docs/tour" />
  <Card title="Variables" href="/docs/basics" />
  <Card title="Standard Library" href="/docs/std" />
</Cards>
