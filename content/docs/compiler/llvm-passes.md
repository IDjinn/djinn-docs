---
title: LLVM passes
description: The pass pipeline djinnc runs at each optimization level, what it adds around it, and what it does about link-time optimization.
---

`djinnc` builds the IR itself (see [Lowering to LLVM IR](/docs/compiler/lowering)) and runs LLVM's [new pass manager](https://llvm.org/docs/NewPassManager.html) through the C API, with a pipeline given as text. It does not choose individual passes: `default<On>` is the standard LLVM pipeline of that level. The flags around it (CPU, hardening, sanitizers, floating point) are in [Optimization & Build Flags](/docs/advanced/compiler-flags).

## Pipeline per level

| Level | Pass pipeline | Code generator | Size attribute |
| --- | --- | --- | --- |
| `-O0` | `default<O0>` | none | |
| `-O1` | `default<O1>` | less | |
| `-O2` | `default<O2>` | default | |
| `-O3` | `default<O3>` | aggressive | |
| `-Os` | `default<O2>` | default | `optsize` on every function |
| `-Oz` | `default<O2>` | default | `minsize` on every function |

A build is **debug** by default (`--debug`): `-O0`, debug information and stack frames. `--release` is `-O2` without them. An `-O` flag, or `optimization:` in `djinn.proj`, wins over the variant.

At `-O0`, a program that passes a constant C string to a function the compiler inlines for it also gets `function(sroa,instcombine,simplifycfg)`, so that the constant folds into the callee.

## What each level runs

These are the passes that matter most in the LLVM 21 pipelines. `opt -passes='default<O2>' -print-pipeline-passes` prints the full list of your LLVM, and `opt` can run it on the `.ll` that `--no-link` writes.

| Passes | O0 | O1 | O2 | O3 |
| --- | --- | --- | --- | --- |
| `always-inline` (`[ForceInline]`) | yes | yes | yes | yes |
| Coroutine passes (`coro-early`, `coro-split`, `coro-cleanup`), needed by `async` | yes | yes | yes | yes |
| `coro-elide` (frame allocation elision) | | yes | yes | yes |
| `inline`, `sroa`, `instcombine`, `simplifycfg`, `sccp`, `ipsccp`, `globaldce` | | yes | yes | yes |
| `licm`, loop unrolling, loop unswitching, `loop-vectorize`, `tailcallelim` | | yes | yes | yes |
| `gvn`, `dse`, `jump-threading`, `slp-vectorizer`, `aggressive-instcombine` | | | yes | yes |
| `argpromotion`, `callsite-splitting` | | | | yes |

Sanitizer passes (`sancov-module`, `asan`, `tsan`) are appended after the pipeline with `--sanitize`.

## The order of a build

1. **Library bitcode import** (`-O1` and up, not for `--tiered`): the small functions of each `.djlib` are linked in as `available_externally`, so they can be inlined.
2. **Internalize** (`-O1` and up, and any object, static or shared library for foreign code): every definition except `main`, `[Export]` functions and runtime symbols becomes internal, so LLVM may inline it and drop it. This is done by `djinnc`, not by an LLVM pass.
3. **Attributes**: size attributes, stack protector and branch protection are added to the functions.
4. **The pipeline**, then the sanitizer passes. In an optimized build without sanitizers, `djinnc` then moves small heap blocks (up to 512 bytes) that never leave their function to the stack. A block can be passed to a function that neither keeps nor frees it. Blocks allocated in a loop stay on the heap.
5. **Code generation** of the object file, then the link.

Building a `.djlib` skips steps 1 and 2. `--emit-ir` runs only the pipeline, without a target machine and without steps 2 and 3 other than the size attribute, and drops the definitions of the standard library and the runtime with `elim-avail-extern,globaldce`; at `-O0` that drop is all it runs.

## Link-time optimization

`djinnc` has **no `--lto` flag** and does not use LLVM's LTO or ThinLTO. The files of your program are compiled into a single module, so inlining across them needs nothing. Across library boundaries it uses the bitcode import above:

- A `.djlib` stores bitcode for its functions of up to 60 instructions, and for any `[ForceInline]` one.
- A function is left out when it is a coroutine or refers to symbols internal to the library. A `[ForceInline]` function left out this way is a warning when the library is built.
- Everything else is a normal call into the library's object code.

The C runtime is a library of native objects, so calls into it are never inlined. `--gc-sections` removes unused code at link time but does not optimize across objects.

## The JIT

| Mode | Pipeline |
| --- | --- |
| `--run` | `default<On>` of the `-O` level (`O0` if none), for the host CPU. When no library object is loaded, everything `main` cannot reach is dropped first. |
| `--run --tiered` | Tier 0 is unoptimized and counts calls and loop iterations, tier 1 recompiles hot functions at `-O1`, tier 2 at the `-O` level (`-O2` if none) with branch weights. |

## Facts djinnc gives the optimizer

`djinnc` states facts in the IR that let these passes remove work. Each one is only added when the compiler has proven or checked it:

- `nsw` / `nuw` on arithmetic that [range analysis](/docs/compiler/runtime-checks#removing-checks) proved cannot overflow.
- `nonnull`, `noundef`, `dereferenceable` and `align` on the `this` of a method, and `nonnull` and `dereferenceable` on `T*` parameters with `non-null-pointers`.
- `mustprogress` on functions with no loops, recursion, suspension or unknown calls. A loop not proven to end is therefore not assumed to end. `willreturn` is never emitted.
- `noreturn` and `cold` on the panic call, so failed checks are laid out out of line.
