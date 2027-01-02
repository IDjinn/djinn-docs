---
title: Language Server
---

`djinn-lsp` is the language server for `djinnc`. It is a separate executable, written in Djinn, that speaks the Language Server Protocol over stdio, and it is what the VS Code extension in `tools/vscode-djinn` talks to.

## Features

- Diagnostics: the lexical lint shows immediately, then the real compiler errors from `djinnc --check` replace it. Unsaved buffers are checked as they are, without saving. Syntax errors come all at once: `--check` skips past a broken statement or declaration and keeps parsing, while a build stops at the first one. A file whose tokens or macros are broken still reports only that error.
- Hover, go to definition, go to type definition, find references, document highlights.
- Rename, with prepare-rename.
- "Did you mean" quick fixes for misspelled variables, functions, members and types. A suggestion is made only when one name in scope is clearly the closest (one edit away, two for long names), so a plain unknown name gets no hint.
- Completion for members (`.`), `::` scopes, imports, locals, globals, keywords and types.
- Signature help.
- Document and workspace symbols, and folding ranges.
- The numbers (`i32`), the intrinsics (`sizeof`, `float_bits`) and the names of `type_trait` have a definition and documentation too, and a type shows the members it gets from its interfaces.
- Semantic highlighting for identifiers and builtin types.
- [Documentation comments](../basics/documentation-comments) (`///` and `/** */`) with XML tags: hover, completion, signature help, diagnostics and rename.

Symbol navigation uses its own tolerant scanner, not the compiler, so it keeps working while the file has errors. Member lookups follow the inferred type of the receiver; when it cannot be inferred, references and rename skip that access.

## Formatting and switch completion

**Format Document** indents `.djinn` code and fixes brace placement: `{` joins its header, `} else` is one line, and a `}` that ends a block of several lines gets its own. It also writes `if (`, `) {` and `operator < (`. Only white space changes. Where statements start comes from the compiler's parser, run in a child process; a file it cannot read, and the bodies of macros, are left as they are.

The hint `redundant-braces` marks an `if` without `else` whose block is a single `return`, `break`, `continue` or `throw`, and offers to remove the braces.

Typing `value.switch` on an enum or a union completes into every variant: a switch expression where a value is expected, `switch (value)` for an enum used as a statement, and an `if` chain of `is` for a union used as a statement.

## Hints on shorter forms

The compiler also points at code that has a shorter form. These are hints: the build is not affected.

| Code | Reports | Quick fix |
| --- | --- | --- |
| `E6028` | a zero cast to a pointer, `(ptr)0`, where `null` says it | yes |
| `E6029` | a variable declared only to be returned by the next statement | yes, unless a comment would be lost |
| `E6030` | three or more elements of an array written one by one right after it is declared: use `[a, b, c]` | no |
| `E6032` | three or more fields of a new or zeroed struct assigned one by one: use `{ .field = value }` | yes, see below |
| `E6038` | a mask of `&`, `\|`, `^` or `~` written in decimal: hexadecimal or binary shows its bits | yes |
| `E6039` | `9223372036854775807` and the like: `i64.MAX_VALUE` says what it is | yes |
| `E6037` | three or more integer constants of a struct numbered `0, 1, 2...`, which an `enum` declares | yes, see below |

The fix of `E6037` writes the `enum`, moves the methods into an `impl` and gives the enum type to the parameters they
compare with the constants. Other places that use the constants as integers then need a cast, and the compiler reports
them. A last `COUNT` constant is removed: `values().length` says it.

## Inline hints

The editor shows in faded text what the code does not write: the type of an `auto` variable, the names of the parameters
of a call (left out when the argument already has that name) and the `return this;` of a method that returns `this`.
They come from the type check, so they follow the code after it checks without errors.

## Missing imports

An error about a type or a function that another namespace declares says which one, and a quick fix adds the `import`:
`string_builder` without `import std::text;`, for example.

## Warnings asked for by attributes

| Code | Reports |
| --- | --- |
| `E6033` | a use of something [`[Obsolete]`](/docs/advanced/attributes) |
| `E6034` | a use of something `[Experimental]` |
| `E6035` | a dropped result that is `[MustUse]` |
| `E6036` | an optimization asked for with `[TailCall(warn)]` or `[AsyncElision(warn)]` that is not possible |

`[Suppress(E6034)]` before a declaration, a statement or an expression hides them there, and any other warning or hint.

The language server adds `naming`, for the C# conventions: PascalCase for types, functions, methods, properties, public
fields and variants, UPPER_CASE for constants, and camelCase for private fields, parameters and locals. Turn it off in `djinn.editor`
with `lint-disable: naming`. Its quick fix renames to the
suggested name in every file that uses it.

The fix of `E6032` writes `*x = { ... };` for zeroed memory and fills the initializer of the declaration otherwise. It is
not offered when it could change a value or lose a comment: zeroed memory of a struct with field defaults, `new T()`, a
field written twice.

## Fix all

A code action on a finding with a quick fix also offers "Fix all <code> in this file", "in this folder" and "in the
project". Folder and project cover the files the server has checked. Fixes that overlap are left for another run, and
the changed files are left unsaved in the editor.

Inside `[Platform(...)]` the server completes the platform words, and hovering one says which targets it covers.

## Building

```bash
djinn-lsp/build.sh <djinnc> [runtime dir]
```

This builds the runtime library (it needs `clang` and `llvm-ar` or `ar`, because the JSON parsing comes from the runtime's yyjson through `std::util::Json`) and then `djinn-lsp/build/djinn-lsp` (`.exe` on Windows). The compiler used to build it must be recent enough to compile `std`. The compiler it runs for diagnostics needs `--check` support.

## How the compiler check runs

The server finds the nearest `djinn.proj` above the file and runs `djinnc` on that project's `sources`, `libs` and `library-mode`, with `--check --diagnostics-format=json`. A file outside any project is checked on its own with `--std`. The project's [language version](../advanced/language-versions), `overflow:` and `warn-overflow:` go to the compiler too; the version needs djinnc 0.8 or newer. Checks are debounced and are cancelled when new input arrives.

## Settings

The client passes these as `initializationOptions` and `workspace/didChangeConfiguration`:

| Option | Default | Meaning |
| --- | --- | --- |
| `compilerPath` | discovered | `djinnc` with `--check` support. Also read from `DJINNC`. |
| `runtimeDir` | discovered | Folder that contains `core/`. Also read from `DJINN_RUNTIME_DIR`. |
| `stdDir` | `../std` of the runtime | Standard library. Also read from `DJINN_STD_DIR`. |
| `checkOnChange` | `true` | When `false`, the compiler runs on open and save only. |
| `debounceMs` | `500` | Quiet time before the compiler check runs. |

The server also answers a custom `djinn/info` request with the compiler, runtime and std it settled on, and the number of indexed files.

## VS Code

The extension in `tools/vscode-djinn` starts the server and adds `Djinn: Build`, `Djinn: Build and Run`, `Djinn: Check Project` and `Djinn: Restart Language Server`, plus a `djinn` task type and a `$djinnc` problem matcher. Typing `///` above a declaration writes its documentation comment, and the `>` of an XML tag adds the closing tag (`djinn.documentation.*`). Settings are under `djinn.*`.
