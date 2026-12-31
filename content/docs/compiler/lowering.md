---
title: Lowering to LLVM IR
description: Every stage between a .djinn file and LLVM IR, and what each language construct becomes.
---

This page follows a program through `djinnc`, from source files to the [LLVM IR](https://llvm.org/docs/LangRef.html) module that the optimizer receives. It describes the compiler in `djinnc/src/` as it is today; what happens after that module is in [LLVM passes](/docs/compiler/llvm-passes).

## The stages

| # | Stage | What it does | Stops the build on |
| --- | --- | --- | --- |
| 1 | Read | Reads your files, the core library, the standard library sources when it is not linked prebuilt, and loads each `.djlib` (interface, object and bitcode). Platform files (`*.windows.djinn`, ...) are selected here. | A file or library that cannot be read |
| 2 | Lex | Turns every source into one shared token list. A `.djlib` interface is already tokens and is only unpacked. | Lexical errors |
| 3 | Collect | Records all type names, then all macros, so that either can be used before it is declared. | Macro declaration errors |
| 4 | Parse | Builds one AST for the whole program. Macros are expanded here; procedural macros run in an in-process JIT. | Syntax errors |
| 5 | Declarations | `SemanticAnalyzer` collects imports, interfaces, structs, impls and functions, resolves their signatures and checks that types conform to their interfaces. | Semantic errors |
| 6 | Type check | `TypeChecker` types every expression, instantiates generics, evaluates `constexpr` code, and tracks moves, borrows and null narrowing. | Type errors |
| 7 | Layout and lints | Declares the LLVM struct types and runs the lint warnings. | Layout errors |
| 8 | [Range analysis](/docs/compiler/runtime-checks#removing-checks) | Proves integer checks that can never fail. Only in optimized builds (and for `--warn-overflow`). | |
| 9 | [Async elision](/docs/compiler/async-elision) | Turns `async` functions that can never suspend into plain functions. | |
| 10 | Effects and contracts | Infers effects, audits `writes`, `atomic` and `[Pure]`, and marks the contract clauses it can prove. | Effect and contract errors |
| 11 | Progress proof and rewrites | Marks functions that certainly make progress (LLVM `mustprogress`), then applies the [tree rewrites](#tree-rewrites). | |
| 12 | Code generation | Emits LLVM IR through the LLVM C API. | Unsupported constructs, missing `main` |
| 13 | Verify | `LLVMVerifyModule` checks the module. A failure here is a compiler bug. | Invalid IR |

With `--check` the compiler stops after stage 10 and emits nothing. With `--target web` it also stops there, and a separate JavaScript emitter walks the typed tree: the web build produces no LLVM IR, so the rest of this page and [LLVM passes](/docs/compiler/llvm-passes) do not apply to it.

## What is rewritten before code generation

`djinnc` has no intermediate representation of its own between the AST and LLVM IR. "Lowering" is done in three places.

### While parsing

| Construct | Becomes |
| --- | --- |
| Macro use (declarative or procedural) | The expanded syntax |
| `?:` followed by `return`, `break`, `continue` or `throw` | An explicit test and jump |
| `[NativeError(...)]` on an `extern "C"` function | The extern under a hidden name, plus a function with the visible name that calls it, tests the result and throws |
| `uow(Name)` on a method (done right after parsing) | An `atomic` region over the `writes` operands, wrapped in the unit of work's `require` and `ensure` |

### Tree rewrites

These run after every analysis, so diagnostics, the borrow checker and `constexpr` evaluation only ever see the program as written. `--no-lowering=<name>` turns one off (a comma list, or `all`).

| Name | Rewrite |
| --- | --- |
| `single-contains` | `[a].contains(x)` becomes `a == x` (integers, floats and enums without payload, both of the same type) |
| `contains` | `[a, b, c].contains(x)`, or the same on a `constexpr` array, compares `x` with the constants: no array and no loop |
| `text-switch` | A `switch` on text whose labels are all literals dispatches on length and bytes instead of calling `operator ==` label by label |

### During code generation

| Construct | LLVM IR |
| --- | --- |
| Local variable | An `alloca` in the entry block, with loads and stores. The optimizer promotes it to registers. |
| `if`, `while`, `do`, `for` | Basic blocks and branches |
| `switch` on an integer or enum | An LLVM `switch` |
| Generic function or type | One concrete copy per set of type arguments (created by the type checker). Type arguments are not boxed. |
| Operator overload, property, indexer | A direct call |
| Lambda | A separate function whose first parameter is a heap block with the captured values. The value itself is the pair `{ code, env }`. |
| Value that needs `dispose` | A call at every exit of its scope (end of block, `return`, `break`, `continue`, `throw`). A value that may have been moved carries a one bit drop flag. |
| Function with `throws` | Returns a record `{ i32 tag, payload }`: tag 0 is success, tag k the k-th listed error. There is no unwinding and no global state. |
| `try`, a call that propagates | A test of the tag and a branch |
| `async` function that suspends | An LLVM [coroutine](https://llvm.org/docs/Coroutines.html) (`presplitcoroutine`, `llvm.coro.*`). `await` registers with the scheduler and suspends. |
| Large struct or array returned by value (optimized builds) | A second form of the function, `name.into`, builds the result where the caller wants it, so it is not copied |
| `extern "C"` function with struct parameters | Declared with the C signature, and called through a wrapper that keeps the Djinn one |
| `[Unroll]`, `[Vectorize]` and similar on a loop | `llvm.loop` metadata |
| `T*` parameter or return (feature `non-null-pointers`) | `nonnull` and `dereferenceable` |
| `--ieee754=none` or `--fp-env=strict` | Fast-math flags, or constrained floating-point intrinsics, applied to the finished module |
| Checks (overflow, index, null, ...) | A compare and a branch to a block that calls `__djinn_panic`. See [Runtime checks](/docs/compiler/runtime-checks). |

Your `main` is emitted as `__djinn_sync_main`. The compiler generates the real `main`, which starts the runtime when the program needs it, calls yours, runs the event loop for an `async` main and turns an uncaught error into a report.

## Seeing the IR

| Command | What the `.ll` file holds |
| --- | --- |
| `djinnc app.djinn --no-link -o app` | The module as code generation left it, before any LLVM pass. Coroutines are still unsplit. |
| `djinnc app.djinn --keep-ir -o app` | The same, and the program is also built and linked. |
| `djinnc app.djinn --emit-ir -O2 -o app` | The module after the `-O2` pipeline, without the standard library and runtime code. |
| `djinnc app.djinn --emit-asm -O2 -o app.s` | No `.ll`: the assembly. |

`--emit-ir` runs the pipeline without a target machine, so its vectorization and cost decisions can differ from the object file. Use `--emit-asm` to see what actually runs.

Default builds are debug builds: the IR has debug information and calls to `__djinn_frame_push` and `__djinn_frame_pop` (stack traces). Add `--release` to read cleaner IR.

`--emit-tokens` and `--emit-ast` show the earlier stages, and `--stats` the time spent in each.

## Where the code is

| Area | Directory |
| --- | --- |
| Driver: the order of the stages | `djinnc/src/main.djinn` |
| Lexer, parser, macros | `djinnc/src/lexer`, `djinnc/src/parser`, `djinnc/src/ast` |
| Declarations and type checking | `djinnc/src/semantic/analyzer`, `djinnc/src/semantic/checker` |
| Range analysis, async elision, effects | `djinnc/src/semantic/range`, `semantic/async`, `semantic/effects` |
| Tree rewrites | `djinnc/src/semantic/lowering` |
| LLVM IR generation and object writing | `djinnc/src/codegen` |
