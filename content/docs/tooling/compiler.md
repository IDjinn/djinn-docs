---
title: The Compiler
description: djinnc options, projects, optimization, the JIT and the bootstrap.
---

## Pipeline

```
source -> Lexer -> Parser (AST) -> semantic analysis -> LLVM-C codegen -> object -> clang/lld + runtime
```

Objects are written directly through [LLVM](https://llvm.org/) (`LLVMTargetMachineEmitToFile`). The `.ll` file is only written with `--emit-ir`, `--no-link` or `--keep-ir`.

Each stage is described in [Compiler internals](/docs/compiler/lowering), with the [LLVM passes](/docs/compiler/llvm-passes) of each optimization level.

## Basic usage

```bash
djinnc hello.djinn -o hello --runtime-dir runtime
djinnc app/ -o build/app            # a directory with a djinn.proj
djinnc a.djinn b.djinn -o app       # several files share types and namespaces
```

### Subcommands

| Command | Effect |
|---|---|
| `djinnc test <project dir> [--watch]` | Build and run the tests of a project. `--watch` reruns them when a source changes (`--watch-runs <n>`). |
| `djinnc new [name] [--target=web\|windows\|executable\|library]` | Create a project. Asks for the target when it is missing. |
| `djinnc init [--target=...]` | Write a `djinn.proj` for this folder, step by step. |
| `djinnc doctor [dir] [--target=...]` | Check the toolchain, `djinn.proj` and the libraries the target needs. |
| `djinnc interactive` | Guided mode: asks a few questions, then does the step. |
| `djinnc --help`, `djinnc --version` | Every option, or the version. |

Exit codes: `0` for success, `1` for a compile or link error, `2` for a bad command line.

| Option | Effect |
|---|---|
| `-o <path>` | Output executable. |
| `--debug`, `--release` | Build variant (default `--debug`), see [below](#debug-and-release). |
| `-O1`, `-O2`, `-O3`, `-Os`, `-Oz` | Optimization level. |
| `--std`, `--std-dir <dir>` | Compile the standard library too. |
| `--runtime-dir <dir>` | Directory with the runtime C sources. |
| `--runtime-lib <lib>` | Link a prebuilt runtime instead of recompiling it. |
| `--lld` | Call [`lld-link`](https://lld.llvm.org/) / `ld.lld` directly. Needs `--runtime-lib`. |
| `--cpu <name\|native>`, `--features <+a,-b>` | Target CPU and features. |
| `--target <triple>` | Target triple. Non-x86 targets only support `--emit-ir`. |
| `--link-arg <arg>` | Extra linker argument (repeatable). |
| `--version` | Print the compiler version. |
| `--type=<type>` | `executable` (default), `library` (`.djlib`), `static-library`, `shared-library` or `object`. |
| `--check` | Type-check only and produce nothing. Reports every syntax error it can. |
| `--run` | Run `main` in process through the JIT (see [below](#running-with-the-jit)). |
| `--diagnostics-format=text\|json` | How errors are printed. |
| `--lib <file.djlib>`, `--lib-dir <dir>` | Link a library (repeatable). Libraries named in `libs:` are found in `--lib-dir`. |
| `--inspect-lib <file>` | List what a `.djlib` contains. `--sections-only` shows the header and sections only. |
| `--overflow=wrap\|checked`, `--warn-overflow` | Integer overflow mode and warnings, see [below](#integer-overflow). |
| `--contracts=check\|observe\|ignore` | How `require`, `ensure` and `invariant` behave. |
| `--strict-externs` | An `extern` is visible only in its own file. |
| `--lang=<major.minor>`, `--lang-feature=<name>` | Language version and features. |
| `-l<name>`, `-L<dir>` | Link a system library, or add a library directory. |
| `--verify-ranges` | Check at run time that the range analysis was right. |

## Debug and release

A build without a flag is a **debug** build: `-O0`, debug information (on Windows also a PDB) and the stack frames behind panic reports and `Error.stackTrace`. `--release` is `-O2` without any of those; use it for what you ship. `--stack-frames` and `-g` bring them back, and `Build.Debug` follows the variant. The last line of a build names it: `done 'app' (debug, overflow: wrap)`.

## Integer overflow

Arithmetic without a suffix **wraps**. `--overflow=checked`, or `overflow: "checked"` in `djinn.proj`, checks it; the standard library is built checked. Suffixes fix the behavior of one value, see [Numbers](/docs/types/numbers).

| Warning | Reports |
|---|---|
| `E6012` | Arithmetic that wraps in a function whose `throws` lists `Overflow`. |
| `E6013` | With `--warn-overflow` (`warn-overflow: true`): checked arithmetic or a narrowing cast without a suffix that can panic. |
| `E6014` | A `throws` that lists `Overflow` where nothing throws it. |

## Other options

| Option | Effect |
|---|---|
| `--lang=<major.minor>`, `--lang-feature=<name>` | [Language version](/docs/advanced/language-versions) of the sources. |
| `--progress=auto\|plain\|off` | Progress bar on a terminal, one line per stage elsewhere. |

In `djinn.proj`, `test-excludes:` lists files of `sources:` that a test build leaves out because its `test-libs:` already contain them.

## Looking at the output

| Option | Effect |
|---|---|
| `--emit-tokens` | Dump the tokens and stop. |
| `--emit-ast` | Print the AST with `<line:col>` and stop. |
| `--emit-ir` / `--keep-ir` | Write `<output>.ll`; `--keep-ir` also links. |
| `--emit-asm` | Write the assembly and stop. |
| `--stats` | Files, tokens, AST nodes, arena usage and time per phase. |
| `--show-async` | Include the compiler-generated async infrastructure in the view modes. |

The view modes show only the files you pass as inputs; the runtime and the standard library are dependencies and are not dumped.

## Running with the JIT

`--run` executes `main` in process through [ORC LLJIT](https://llvm.org/docs/ORCv2.html) instead of writing an object and linking. The exit code of `main` is the exit code of `djinnc`. It needs `--runtime-lib` and the host target, and it drops everything `main` cannot reach before compiling.

```bash
djinnc app.djinn --run --runtime-lib build/runtime/djinn_runtime.lib
```

### Tiered JIT

`--tiered` adds three tiers while the program runs:

1. **Tier 0** — unoptimized code that counts how often each function is entered and each loop iterates.
2. **Tier 1** — once a function reaches the threshold (`--tier-threshold=<n>`, default 1000) and no new function has started for `--tier-settle=<ms>` (default 100), it is recompiled at `-O1` with a counter on every branch.
3. **Tier 2** — after `4n` branch events it is recompiled at `-O2` with `!prof branch_weights` taken from those counters.

Every function forwards to its newest version. There is no on-stack replacement, so a loop already running stays in its tier until its function is called again. Coroutines, variadic functions, functions taking structs by value and `main` stay in tier 0. It does not support `-g`.

## Async elision

An `async` function that can never suspend is compiled as a plain function and reported with warning `E6004`. Pass `--no-async-elision` to keep every `async` function a coroutine. See [Async / Await](/docs/async/async-await).

## Projects

A `djinn.proj` describes a build:

```yaml
compiler:
  library-mode: true
  output:
    file: "mylib.djlib"
    directory: "build/libs"
  libs: ['std']
```

Libraries, `libs:`, `native-libs:` and `--lib-dir` are covered in [Library Compilation](/docs/advanced/libraries).

## Environment variables

| Variable | Effect |
|---|---|
| `DJINN_CLANG` | [clang](https://clang.llvm.org/) executable used to link. |
| `DJINN_LLD_LINK` | [`lld-link`](https://lld.llvm.org/) executable (Windows `--lld`). |
| `DJINN_LD_LLD` | `ld.lld` executable (Linux `--lld`). |
| `DJINN_CRT_DIR`, `DJINN_DYNAMIC_LINKER` | Startup files and loader for Linux `--lld`. |
| `DJINN_STD_DIR` | Location of `std/`. |

## Bootstrap

`djinnc` compiles itself. The seed builds `stage1`, `stage1` builds `stage2`, `stage2` builds `stage3`, and the build is correct when the IR of `stage2` and `stage3` is identical:

```bash
bash tools/bootstrap.sh --seed <djinnc> --runtime-dir runtime
```

The script also compiles and runs every sample with each stage and compares a benchmark against `tools/bench.reference.json`.
