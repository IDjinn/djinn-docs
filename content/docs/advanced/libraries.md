---
title: Library Compilation
---

A Djinn library is a `.djlib` file. It holds the compiled object, the Djinn interface of the library and the bitcode of its small and `[ForceInline]` functions. A consumer keeps the full language: macros, attributes, generics, `constexpr`, reflection and overflow modes all work across the boundary. Consumers do not need the library source.

## Building a library

```bash
djinnc lib.djinn --library -o lib.djlib        # build a library (no entry point is generated)
djinnc app.djinn --lib lib.djlib -o app.exe    # use it (repeat --lib for several)
djinnc --inspect-lib lib.djlib                 # header, sections, integrity and the interface
djinnc --inspect-lib lib.djlib --sections-only # header and sections only
```

`--library` is the same as `--type=library`. A `.djlib` output name also works without the flag.

Rebuilding a library whose contents are byte for byte the same leaves the existing file untouched, so its timestamp
does not change and build systems do not rebuild the consumers.

## Using a library

Name a library with `--lib <file>`, or list it in `libs:`. A name in `libs:` resolves to `<lib dir>/<name>.djlib`.
The lib dir comes from `--lib-dir` and defaults to `build/libs`.

```bash
djinnc app.djinn --lib build/libs/mathlib.djlib -o app.exe
djinnc app.djinn --lib-dir build/libs --std -o app.exe
```

Generic instances, `constexpr` functions and macros stay in the interface, so they are expanded in your program.

## Projects

A `djinn.proj` builds a library with `type: "library"` under `output:`. The `libs:` key sits under `compiler:`:

```yaml
compiler:
  output:
    type: "library"
    file: "mylib.djlib"
    directory: "build/libs"
  libs: ['std', 'testing']
  sources: ['../src/extra.djinn']
```

- `libs:` lists what the project uses: `std`, or a library name as above.
- `sources:` adds files outside `src/`, relative to the project.
- `test-excludes:` names files that a test build (`djinnc test`, or `--tests`) leaves out, because its `test-libs:` already contain them.
- `reflection-mode: all` is the same as `--reflect-all`.

Import a library after `namespace`: an `import` above it does not expose the names.

## The standard library as a `.djlib`

`--std` links `<lib dir>/std.djlib` when that file exists. Without one there, a build for the host links the one installed with the compiler (`lib/std.djlib`, or `lib/debug/std.djlib` for a debug build), unless `--std-dir`, `DJINN_STD_DIR` or `--sanitize` asks for the sources. When there is none, `std` is compiled from source, and only its errors are shown, not its warnings.

```bash
bash tools/build_std.sh djinnc build/libs/std.djlib --runtime-dir runtime --runtime-lib <runtime lib>
djinnc app.djinn --std --lib-dir build/libs -o app.exe
```

## Dependencies between libraries

A library records the libraries it was built on (every one named by `--lib` or `libs:` while building it, except `std`).
The compiler loads them transitively, so a program names only what it uses:

```bash
djinnc shapes.djinn --library -o libs/shapes.djlib
djinnc drawing.djinn --library -o libs/drawing.djlib --lib libs/shapes.djlib
djinnc app.djinn --lib libs/drawing.djlib -o app.exe     # shapes comes along
```

A dependency is looked for among the libraries asked for, next to the library that needs it, in `--lib-dir`, and in the
installed toolchain. The compiler reports:

- a missing dependency;
- a dependency whose interface changed since the library was built. Build the dependent again;
- a dependency from another compiler version;
- a dependency cycle.

`--inspect-lib` lists the dependencies as `depends:`.

## Version policy

A compiler reads only libraries written by a compiler of the same `major.minor` version. The patch number does not matter.
Any other library is refused with a message that names the compiler that wrote it. Build the library again.

The header also stores a hash of the interface. A consumer refuses a library whose interface does not match that hash
(`is stale`). `--inspect-lib` prints the hash and whether the header is intact.

## Language version

A library is written in the language version its project declares (`language:` and `language-features:`, or `--lang` and
`--lang-feature`). The library keeps that version and its feature list, whatever the consumer declares. A library that needs
a newer language, or a feature this compiler does not have, is refused.

## Supported platforms

`targets: [windows, linux]` under `compiler:` lists the platforms a project supports. The words are the platforms of
`[Platform(...)]`: `windows`, `linux`, `macos`, `android`, `ios`, `web`, and the groups `desktop`, `mobile` and `native`.
A consumer refuses a library that does not support the platform it builds for. A library without the list is accepted
everywhere.

## Inlining across the boundary

A library stores the bitcode of its small exported functions (at most 60 instructions), and of every exported function
marked [`[ForceInline]`](/docs/advanced/attributes), whatever its size. A consumer built with `-O1` or higher (not
`--tiered`) inlines them. At `-O0` calls stay calls. A coroutine, or a body that refers to symbols internal to the
library, cannot cross the boundary. Building a library warns about a `[ForceInline]` function in that case.

## Hardened and sanitized libraries

`--run`, `--tiered` and procedural macros run library code inside the compiler.

- A library built with `--harden=strict` works there.
- A library built with `--sanitize=address` or `thread` still provides its procedural macros, which run without instrumentation. `--run` refuses to execute it: link a program instead.
- `--sanitize` together with `--run` is an error.

## Generic deduplication

Monomorphized generic functions (for example `arr<i32>::push`) use `LinkOnceODR` linkage with COMDAT groups. If a library
and user code instantiate the same generic type, the linker keeps one copy and reports no duplicate symbol.

## Flags

| Flag | Description |
|------|-------------|
| `--library`, `--type=library` | Build a library. No `main` is required. |
| `-o file.djlib` | Output file. |
| `--lib <file.djlib>` | Link a library (repeatable). |
| `--lib-dir <dir>` | Where `libs:` names are found. |
| `--std`, `--std-dir <dir>` | Use the standard library. |
| `--no-compress` | Store the sections of a `.djlib` raw. |
| `--inspect-lib <file>` | List what a `.djlib` contains. |
| `--sections-only` | With `--inspect-lib`: header and sections only. |
| `--emit-lib-view` | Write the inspection text while building. |
| `--reflect-all`, `--reflect-annotated` | Which types keep reflection data. |
| `--strict-externs` | An `extern` is visible only in its own file. |

`--lib` is the flag for linking a library. `-l` links a system library, with `-l<name>`.
