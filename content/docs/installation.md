---
title: Installation
description: Install a released djinnc, or build it from source, and compile your first program.
---

## Install a release

Releases are built for linux-x86_64 and windows-x86_64 and contain `djinnc`, `djinn-lsp`, `djinn-scaffold`, the runtime and the standard library.

```bash
curl -fsSL https://github.com/IDjinn/djinn/releases/latest/download/install.sh | sh    # Linux
```

```powershell
irm https://github.com/IDjinn/djinn/releases/latest/download/install.ps1 | iex         # Windows
```

The installer asks whether to also install the VS Code extension (a checkbox on Windows, a prompt on Linux) and registers an auto update (cron on Linux, a scheduled task on Windows, every 6 hours). Linking a program needs [`clang`](https://clang.llvm.org/) on `PATH` (or set `DJINN_CLANG`).

On Windows there is also a setup wizard, `djinn-<tag>-windows-x86_64-setup.exe` (per user, no administrator rights): checkboxes for the VS Code extension, auto update and PATH, and an entry in *Apps > Installed apps* to uninstall. `/VERYSILENT /TASKS="extension,autoupdate,addtopath"` installs unattended.

The optional components are off unless you pick them. `--ui` adds the UI framework libraries, `--vulkan` adds the Vulkan renderer (it implies `--ui`), and `--android` adds the Android libraries and build tools. The Windows wizard offers the same choices as components.

| Script option | PowerShell | Effect |
|---|---|---|
| `--extension`, `--no-extension` | `-Extension`, `-NoExtension` | Install the VS Code extension, or do not ask. |
| `--ui` | `-Ui` | Install the UI framework libraries. |
| `--vulkan` | `-Vulkan` | Install the Vulkan renderer (implies `--ui`). |
| `--android` | `-Android` | Install the Android libraries and build tools. |
| `--no-auto-update` | `-NoAutoUpdate` | Do not register the auto update. |
| `--no-path` | `-NoPath` | Do not change the user PATH. |
| `--prefix <dir>` | `-Prefix` | Install somewhere else. |
| `--version <tag>` | `-Version` | Install that release. |
| `--quiet`, `-y` / `--yes` | `-Quiet` | Less output; `-y` never asks questions. |

The toolchain is installed in `~/.djinn` (Windows: `%LOCALAPPDATA%\Djinn`, or `DJINN_HOME` when set) as `versions/<tag>` plus a `current` link that updates swap atomically. Update by hand with `djinn-setup update` (on Windows, `djinn-setup.ps1 -Mode update`) and remove with `djinn-setup uninstall`. The VS Code extension and `djinn-lsp` use this `djinnc` automatically (`djinn.compilerPath` and `djinn.server.path` override it).

## Compile your first program

```djinn title="hello.djinn"
import std::sys;

void main() {
    Console.printf("Hello world!\n");
}
```

```bash
djinnc hello.djinn -o hello --std
./hello
```

`--std` adds the standard library, where `Console` lives. A build is a debug build unless you pass `--release`. `djinnc hello.djinn --run --std` compiles in memory and runs the program through a JIT.

## Build from source

`djinnc` is written in Djinn, so building it needs an existing `djinnc` (the *seed*): any release, or `stage0-final`.

- **[LLVM 21](https://llvm.org/)** with the C API shared library (`LLVM-C.dll` on Windows, `libLLVM-C.so` on Linux), on `PATH` (or `LD_LIBRARY_PATH`) when `djinnc` runs.
- **[clang](https://clang.llvm.org/)** on `PATH`, used to link.
- **Bash** for the helper scripts (Git Bash on Windows).
- Optional, for `--lld`: [`lld-link`](https://lld.llvm.org/) on Windows (from a Visual Studio developer shell, so `LIB` is set) or `ld.lld` on Linux.

From the repository root:

```bash
bash tools/bootstrap.sh --seed <path to djinnc> --runtime-dir runtime
```

The script builds `stage1` with the seed, `stage2` with `stage1` and `stage3` with `stage2`, then checks that the IR of `stage2` and `stage3` is identical (the fixpoint). To build only the compiler:

```bash
djinnc djinnc -o build/stage2/djinnc --runtime-dir runtime
```

A compiler built this way takes the runtime from `--runtime-dir runtime`. To skip compiling it on every build, build it once and link the library:

```bash
bash tools/build_runtime.sh --out build/runtime
djinnc hello.djinn -o hello --std --runtime-lib build/runtime/djinn_runtime.lib
```

On Linux the library is `libdjinn_runtime.a`. With a source build, `--run` needs `--runtime-lib`.

See [The compiler](/docs/tooling/compiler) for every option.

## Troubleshooting

- **`undefined variable 'Console'`** — add `import std::sys;` and `--std` (or `libs: ['std']` in `djinn.proj`).
- **`LLVM-C.dll` not found** — add the LLVM `bin` directory to `PATH`.
- **Undefined `__asan_*` symbols** — the runtime library was built with ASan; use a release build of it.
- **`undefined symbol: LLVM...` with `--lld` on Windows** — rebuild `stage1`; older builds did not translate the `-L` and `-l` entries of `native-libs`.
