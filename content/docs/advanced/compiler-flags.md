---
title: Optimization & Build Flags
---

This page explains what `djinnc` does to make a program fast, which flags it passes to [LLVM](https://llvm.org/), [clang](https://clang.llvm.org/) and the linker,
and what can surprise you. Everything here describes the compiler as it is today.

## How a build works

`djinnc` does not call `clang -O2` on your code. It builds [LLVM IR](https://llvm.org/docs/LangRef.html) itself, runs LLVM's optimization pipeline on
it through the C API, and writes an object file. [clang](https://clang.llvm.org/) (or [`lld`](https://lld.llvm.org/) with `--lld`) is only used afterwards, to link
that object with the runtime.

| Stage | Done by | Controlled by |
| --- | --- | --- |
| Range analysis, async elision, constant evaluation | `djinnc` | `-O`, `--no-range-opt`, `--no-async-elision` |
| IR optimization (inlining, loop and scalar passes) | [LLVM pass pipeline](https://llvm.org/docs/NewPassManager.html) | `-O0` … `-Oz` |
| Machine code generation | [LLVM backend](https://llvm.org/docs/CodeGenerator.html) | `-O`, `--cpu`, `--features`, `--target` |
| Floating-point semantics | `djinnc` (IR) and LLVM | `--ieee754`, `--fp-env` |
| Linking with the runtime | `clang`, `lld-link` or `ld.lld` | `--lld`, `--link-arg`, `-g`, `DJINN_*` variables |

## Optimization levels

The default is **`-O0`**: no optimization, fast compile, slow code. Pass a level for anything you measure or ship.

| Level | IR pipeline | Backend | Use it for |
| --- | --- | --- | --- |
| `-O0` | `default<O0>` | none | debugging, quick edit/run cycles |
| `-O1` | `default<O1>` | less | fast builds that still run reasonably |
| `-O2` | `default<O2>` | default | normal release builds |
| `-O3` | `default<O3>` | aggressive | hot numeric code; larger and slower to compile |
| `-Os` | `default<O2>` plus `optsize` on every function | default | smaller code |
| `-Oz` | `default<O2>` plus `minsize` on every function | default | smallest code |

`-Os` and `-Oz` run the `-O2` pipeline and mark each function as size-sensitive, so LLVM's size heuristics
(inlining and unrolling thresholds) apply. They are not the dedicated LLVM size pipelines, so the result can be
larger than `clang -Oz` would give.

### What optimization turns on in `djinnc`

- **Range analysis.** With any `-O` above `-O0`, an overflow or division check that the compiler can prove
  never fails is removed. It follows the possible values of each expression: `(i32)a + (i32)b` with two `u8`
  cannot overflow, `(x & 255) * 3` cannot overflow, `n + 1` inside `if (n < 100 && n > -100)` cannot overflow,
  `a / 7` cannot divide by zero, and the counter of a loop with constant bounds stays in range. When the range
  is unknown (`a + b` of two arbitrary `i32`) the check stays. At `-O0` every check stays.
  `--no-range-opt` keeps all the checks even when optimizing. `--verify-ranges` is the safety net: it
  keeps the checks the analysis removed and stops with a report if one of them would have failed, which finds
  a wrong proof.
- **Async elision.** An `async` function that can never suspend is compiled as a plain function. See
  [Async/await](/docs/async/async-await). `--no-async-elision` keeps every one as a coroutine.
### Optimization does not change the language's behavior

Plain integer arithmetic wraps by default, or is checked with `--overflow=checked` (or `overflow: "checked"` in
`djinn.proj`); see [Numbers](/docs/types/numbers). In a checked build, an optimized build keeps the check unless the
range analysis proves it unnecessary, so a program that stops on overflow at `-O0` also stops at `-O3`. The
optimization level does not change which value a program computes. Use the `w` suffix for a wrapping operation in
any file.

### `--run` and `--tiered`

`--run` compiles in memory and runs `main`. It uses the code generation level of `-O` (none by default, so
startup stays fast). `--tiered` starts at tier 0 with no optimization and recompiles the hot functions at `-O1`
and later `-O2` (or the `-O` level you gave) while the program runs. Both need the host target.

## Floating point

`--ieee754` and `--fp-env` decide what the optimizer may assume about floats. The default is IEEE 754-2019
with round-to-nearest and no observable exception flags. See [IEEE 754](/docs/types/numbers#ieee-754) for the
revisions and the strict environment.

**`--ieee754=none` is not a normal optimization level.** It lets [LLVM](https://llvm.org/docs/LangRef.html#fast-math-flags) assume there are no NaN values and no
infinities, ignore the sign of zero, reassociate operations and fuse `a * b + c` into one rounding, and it
may flush subnormal numbers to zero. A comparison such as `x != x` or a check for infinity can be removed,
and results can differ between `-O` levels and between CPUs. The setting applies to the code you compile, including the generics of other libraries that are instantiated in
your program. The standard library is built with its own `ieee754: "2019"` and `fp-env: "default"` (in
`std/djinn.proj`), so its compiled functions keep full IEEE semantics. Use `none` only when you know the data has
no NaN or infinity.

### Libraries built with another mode

A library (`.djlib`) records the IEEE 754 revision it was built with, and `djinnc` compares it with the project that
imports it:

| Library | Project | Message |
| --- | --- | --- |
| `none` | `2019`, `2008` or `1985` | **Warning.** A NaN or an infinity that the project passes to the library becomes undefined behavior inside it, and its results may not be IEEE 754 values. |
| a revision | `none` | None: values stay valid, they are just optimized less. |
| a revision | another revision | Information only: `+ - * /` agree, only which operations exist (`fma`, `minimum`) differs. |
| same | same | None. |

Libraries written before this was recorded are not compared.

## Target CPU and features

| Option | Effect |
| --- | --- |
| (none) | A generic CPU for the target: the program runs on any machine of that architecture. |
| `--cpu <name>` | Tune and enable the instructions of that CPU (for example `skylake`, `znver3`). |
| `--cpu native` | The CPU and the feature list of the machine running `djinnc`. |
| `--features +avx2,-avx512f` | Turn individual features on or off on top of the CPU. |

`--cpu native` can produce instructions (AVX-512, for example) that other machines do not have, so the program
may crash with an illegal instruction on them. Use it for programs you only run where you build them.

`--run` and procedural macros run on the host: without `--cpu`, the in-process compiler uses the host CPU,
while an ahead-of-time build uses the generic one. The two can differ in speed, and with `--ieee754=none`
in results.

## Debug information

`-g` writes debug information, and is independent of `-O`: a `-O2 -g` build is optimized and has debug
information. The web target also treats `-g` as a debug build (indented HTML, no long-lived caching of the
runtime). `--tiered` does not support `-g`.

On Windows the linker always receives debug options (`-g` for [clang](https://clang.llvm.org/), `/debug` for [`lld-link`](https://lld.llvm.org/)), so a Windows
executable carries a `.pdb` even without `-g`. With `/debug`, `lld-link` does not remove unreferenced code or
merge identical functions by default, so Windows binaries are larger than the same build on Linux.

## What the link step passes

You can see and extend these with `--link-arg`.

| Target | Tool | Flags `djinnc` adds |
| --- | --- | --- |
| Linux | [`clang`](https://clang.llvm.org/) | `-fuse-ld=lld -lm`, `-g` with `-g`; `-O2` only when it compiles the runtime sources (no `--runtime-lib`) |
| Windows | `clang` | `-g`, `-fuse-ld=lld`, `-Wl,/defaultlib:legacy_stdio_definitions`, `/subsystem:windows,/entry:mainCRTStartup` with `--windowed` |
| Windows with `--lld` | [`lld-link`](https://lld.llvm.org/) | `/subsystem:console` (or `windows` with `--windowed`), `/defaultlib:msvcrt`, `/defaultlib:legacy_stdio_definitions`, `/debug` |
| Linux with `--lld` | `ld.lld` | `--eh-frame-hdr`, the C runtime start files, `-lc -lm` |
| Android | NDK clang | `-lm -llog -landroid`; `-shared -Wl,-u,ANativeActivity_onCreate` for a `.so` |
| WebAssembly | `wasm-ld` | `--no-entry --export=main --stack-first -z stack-size=1048576 --initial-memory=16777216 --gc-sections --fatal-warnings`, `--strip-debug` without `-g` |

Object code is position independent except on Windows (the target default) and WebAssembly (static).

The web runtime is compiled with `clang --target=wasm32-unknown-unknown -nostdlib -ffreestanding -fno-builtin -O2`.
It always uses `-O2`, whatever level the program uses.

## The runtime library

The C runtime (scheduler, files, sockets, JSON, logger) is built by `tools/build_runtime.sh` with `-O2`. It
uses `-std=c2x -fPIC` on Linux and Android and `-std=c17 -fms-runtime-lib=dll` on Windows. It is compiled
for a generic CPU, so `--cpu` does not affect it.

| Flag | Applies to | What it does |
| --- | --- | --- |
| `-ffunction-sections -fdata-sections` | all runtime objects | One section per function and variable, so a link with `--gc-sections` (`/OPT:REF` on Windows) can drop what a program does not use. It changes size only, never behavior. `djinnc` does not pass `--gc-sections` itself: add it with `--link-arg` when you want it. |
| `-fno-strict-aliasing` | our C code (not `yyjson`) | The runtime handles memory that Djinn code wrote with other types, so the optimizer must not assume that pointers of different types never alias. It costs a little speed and removes a class of miscompiles. |
| `-fwrapv` | our C code (not `yyjson`) | Signed integer overflow in the runtime wraps instead of being undefined behavior. This is not the same as Djinn's default, which stops on overflow; the runtime uses explicit overflow checks where a size must not wrap. | Without `--runtime-lib`, `djinnc` compiles the runtime sources
together with your program at `-O2` using [clang](https://clang.llvm.org/)'s default C standard.

Because the runtime is a precompiled library of native objects, [LLVM](https://llvm.org/) cannot inline its functions into your code:
a call into the runtime is a real call.

The runtime's own checks (`DJINN_ASSERT`) are always on, in every build. They are cheap, and removing them
would give a different program in release and in debug.

### Coroutine frames and memory sanitizers

An `async` function that suspends is a coroutine, and its frame is allocated from the heap. The scheduler keeps
up to 64 freed frames of each size class (64-byte steps, up to 2048 bytes) on free lists, so a program that
starts many short tasks does not call `malloc` for each one.

A frame on a free list is never returned to the allocator until the scheduler shuts down. That is fine for
speed but it hides bugs from [AddressSanitizer](https://clang.llvm.org/docs/AddressSanitizer.html) and valgrind: a use after free, a double free, a resume of a
coroutine that was already destroyed, and an overflow of a few bytes past the frame (the block is rounded up to
its class). When the runtime is compiled under AddressSanitizer, or with `-DDJINN_NO_FRAME_CACHE`, the cache is
not compiled in and every frame goes straight to `malloc` and `free` with its exact size, so those bugs are
reported where they happen.

`--runtime-lib` expects the release runtime that `tools/build_runtime.sh` builds. A sanitizer build of the
runtime has to be built and linked by hand.

## Setting the options in `djinn.proj`

Everything in this page that is a compiler option can also live in the `compiler:` section of `djinn.proj`, so a
build script and a plain `djinnc <project>` run produce the same program:

```yaml
compiler:
  optimization: "O2"     # O0, O1, O2, O3, Os, Oz
  cpu: "skylake"
  features: "+avx2"
  range-opt: false       # same as --no-range-opt
  ieee754: "2019"
  fp-env: "default"
  harden: "standard"     # off, basic, standard, strict ("on" means standard)
  gc-sections: true      # drop unused code and data at link time
  sanitize: "undefined"  # address, undefined, thread, fuzzer (a comma list); off by default
```

A flag on the command line always wins over the project (`-O3`, `--cpu`, `--features`, `--no-range-opt`,
`--ieee754`, `--fp-env`, `--harden=on|off`, `--gc-sections`, `--sanitize=<list>`). An unknown optimization level or `harden` value stops the build with
an error that names it.

## Hardening

Hardening is **on by default** (level `standard`) and never changes what a correct program does. Pick the level
with `--harden=<level>` or `harden:` in `djinn.proj`; `on` is a shortcut for `standard`.

| Level | What it adds |
| --- | --- |
| `off` | Nothing. For a benchmark, or a target where a protection does not link. |
| `basic` | The link protections only (`relro`, `now`, `noexecstack`): no cost in the generated code. |
| `standard` (default, `on`) | `basic` plus the stack protectors in Djinn code (`sspstrong`) and the runtime flags below. |
| `strict` | `standard` plus a canary in **every** function (`sspreq`, `-fstack-protector-all`), zero-initialized locals in the C runtime (`-ftrivial-auto-var-init=zero`), Control Flow Guard on Windows and the shadow call stack on Android arm64. A little slower; zero-fill turns an uninitialized read into a 0 instead of garbage, which can hide that bug. |

| Protection | Where | What it stops | Cost |
| --- | --- | --- | --- |
| [`sspstrong`](https://llvm.org/docs/LangRef.html#function-attributes) stack protector on every function | Djinn code, Linux (not Android yet: its guard lives in a TLS slot that needs per-architecture module flags) | A stack buffer overflow overwriting the return address: the canary changes and the program aborts | About 1–2%; frames with arrays or taken addresses only |
| `-z relro -z now` | link, Linux and Android | Overwriting the GOT (the table of addresses of dynamic functions such as `printf`) to redirect a call | Slightly slower startup: all symbols resolve at load |
| `-z noexecstack` | link, Linux and Android | Running injected code from the stack | None |
| `-pie` | link, Linux (with `clang` or `--lld`) and Android (not for `-shared`) | A fixed load address: ASLR moves the program too | Negligible on 64-bit |
| [`-fcf-protection=full`](https://clang.llvm.org/docs/ClangCommandLineReference.html#cmdoption-clang-fcf-protection) (x86-64) or `-mbranch-protection=standard` (arm64), and the matching module flags in Djinn code | Linux, Android, C runtime and Djinn code | Jumping into the middle of a function: Intel CET (`endbr64`) or ARM BTI/PAC markers on indirect-call targets | Under 1%; the markers are no-ops on CPUs without the feature |
| Control Flow Guard (`cfguard` + `/guard:cf`) | Windows, `strict` only | An indirect call to an address that is not a function start | Small. Checked on this repo: the table has the functions and `--run` (the JIT) still works |
| [ShadowCallStack](https://clang.llvm.org/docs/ShadowCallStack.html) (`shadowcallstack`, `+reserve-x18`) | Android arm64, `strict` only | A return address overwritten on the stack: returns use a separate stack in `x18` | Small; reserves a register |
| `-fstack-protector-strong -fstack-clash-protection` | C runtime, non-Windows | Same canary for the runtime; probes so a large frame cannot skip the guard page | About 1% |
| `-D_FORTIFY_SOURCE=3` | C runtime, non-Windows | Overflow in `memcpy`, `snprintf` and similar when the size is known | Small; needs optimization |

The runtime flags apply when `djinnc` compiles the runtime sources, and in `tools/build_runtime.sh` (set
`DJINN_HARDEN=off|basic|standard|strict`, the same levels). Windows, Android (Djinn code) and WebAssembly do not get the stack protector in Djinn code: Windows links the CRT
as a DLL and the web target has no stack to smash.

`unsafe` blocks keep the protections: raw pointers are where overflows come from. Only behaviors that could
change a correct program would be switched off there, and none is on today.

Code run by the JIT (`--run`, `--tiered`) gets the same stack protector and branch markers as ahead-of-time code,
but never Control Flow Guard or ShadowCallStack; `--no-jit-harden` (`jit-harden: false` in `djinn.proj`) turns the
protections off. Procedural macros run the code of their library, hardened as the library was built. A library built
with `--harden=strict` works in the JIT: on Windows its Control Flow Guard checks pass everything through.

CI runs these paths on Windows x64, Linux x86-64 and Linux arm64. Android builds are checked at link and assembly
level; hardened programs have not been run on an Android arm64 device. Plan and background:
[issue #191](https://github.com/IDjinn/djinn/issues/191).

## Sanitizers

`--sanitize=address|undefined|thread|fuzzer` (a comma list; `address` and `thread` cannot be combined, `off` clears it)
or `sanitize:` in `djinn.proj` instruments the program for debugging. It needs the [`clang`](https://clang.llvm.org/) driver to link, so it is
not available for WebAssembly, Android or `--lld`. It is also an error with `--run`, since the compiler has no
sanitizer runtime, and `--run` refuses a library built with `address` or `thread` (see
[libraries](/docs/advanced/libraries#hardened-and-sanitized-libraries)).

| Sanitizer | What it instruments | Notes |
| --- | --- | --- |
| [`address`](https://clang.llvm.org/docs/AddressSanitizer.html) | Djinn code (an `asan` pass after the optimizer) and the runtime when it is compiled from source | Heap and stack overflows, use after free. The coroutine frame cache turns itself off. Not available on Windows: the sanitizer's `malloc` thunks clash with the dynamic UCRT the runtime links against |
| `thread` | Djinn code (`tsan`) and the runtime when compiled from source | Data races. Not available on Windows |
| `undefined` | The C runtime only | Djinn integer arithmetic is already checked, so there is nothing more to instrument in Djinn code |
| `fuzzer` | Djinn code (LLVM's `sancov-module`: edge counters, the PC table, comparison operands, stack depth, as clang's `-fsanitize=fuzzer`) and the runtime when compiled from source | Links [libFuzzer](https://llvm.org/docs/LibFuzzer.html) without its `main` (see below). Linux executables only; usually with `address` |

### Fuzzing with libFuzzer

With `fuzzer` the program keeps its own `main` and hands the process arguments and a function that takes one input to
`LLVMFuzzerRunDriver`; libFuzzer then runs as it would from the command line (corpus directories, `-max_len`,
`-dict`, `-fork`, ...). Returning 0 keeps the input as a candidate for the corpus; a crash, a sanitizer report, a panic
(such as an integer overflow in checked code) or an `abort` is saved as `crash-<hash>`.

```djinn
extern "C" {
    i32 LLVMFuzzerRunDriver(ptr<i32> argc, ptr<ptr<ptr<i8>>> argv, ptr callback);
    i32 __djinn_args_count();
    ptr<i8> __djinn_args_item(i32 index);
}

unsafe i32 one(ptr<u8> data, u64 size) {
    str input = { .data = (i8*)data, .length = (size)size };
    // parse 'input' and check what must hold
    return 0;
}

i32 main() {
    unsafe {
        mut i32 count = __djinn_args_count();
        mut ptr<ptr<i8>> items = (ptr<ptr<i8>>)__djinn_alloc_zeroed(((u64)count + 1u) * 8u);
        for (mut i32 i = 0; i < count; i = i + 1) {
            items[i] = __djinn_args_item(i);
        }
        return LLVMFuzzerRunDriver(&count, &items, &one);
    }
}
```

```bash
DJINN_SANITIZE=address,fuzzer-no-link bash tools/build_runtime.sh --out build/runtime-fuzz
djinnc fuzz.djinn -o fuzz --sanitize=fuzzer,address -O1 --runtime-lib build/runtime-fuzz/libdjinn_runtime.a
./fuzz corpus/ -max_len=4096
```

A library the target uses (the std included) gets coverage only when it is built with the same `--sanitize`. The
repository's own fuzzers, and how they run around the clock, are in `fuzz/` (its `README.md`).

With `--runtime-lib` the prebuilt runtime is not instrumented, and `djinnc` warns: build it with
`DJINN_SANITIZE=address tools/build_runtime.sh`. `_FORTIFY_SOURCE` is left out of a sanitized build because the
checked `memcpy` and the sanitizer would report the same overflow twice. Only the object code is checked on Windows
(`--emit-asm` shows the `__asan_*` calls); a run with the address sanitizer was not possible there. On Linux the module
constructors the sanitizers add (they register the instrumented globals and the coverage counters) go in `.init_array`.

## Dropping unused code

`--gc-sections` (or `gc-sections: true`) makes the link remove functions and data nothing refers to
(`-Wl,--gc-sections` on Linux, `/opt:ref,icf` on Windows). It is off by default because a program that looks a symbol
up by name at run time would lose it. The runtime is built with one section per function, so this also shrinks it.

For the web target, `wasm-ld` now runs with `-O2` when the program is optimized, and the web runtime is compiled
with `-Wall -Wextra` instead of `-w`. If `wasm-opt` is installed, set `DJINN_WASM_OPT` to its path and an optimized
build is run through `wasm-opt -O2` as well.

## Contracts and obligations

`--contracts=check|observe|ignore` (or `contracts:` in `djinn.proj`) decides what a failed `require`, `ensure` or
`invariant` does: trap, report and go on, or nothing. A library keeps the mode it was built with. `--obligations`
(`=json` for tools) lists the guarantees the compiler tracks and the effects it inferred. See
[Contracts, Effects & Atomic Regions](./contracts).

## Things that can surprise you

| Behavior | Why | What to do |
| --- | --- | --- |
| The program is slow | The default is `-O0` | Pass `-O2` |
| `-Oz` is bigger than expected | It is `-O2` plus a size attribute, not a size-specific pipeline | Compare with `-Os`; measure |
| `NaN` or infinity checks disappear | `--ieee754=none` | Keep the default `2019` |
| Results differ between `--run` and the compiled program | The JIT uses the host CPU; the ahead-of-time build uses a generic one | Pass the same `--cpu` to both, or none |
| Illegal instruction on another machine | `--cpu native` | Use a named CPU or none |
| A check you expected is gone at `-O2` | Range analysis proved it unnecessary | `--verify-ranges` to confirm, `--no-range-opt` to keep it |
| Windows binary has a `.pdb` and is large | The Windows link always uses debug options | Expected today |
| A sanitizer does not see a coroutine frame bug | Freed frames stay on a free list | Build the runtime with the sanitizer or `-DDJINN_NO_FRAME_CACHE` |
