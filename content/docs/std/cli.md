---
title: Command Line (cli)
---

## Overview

`std::cli` turns the command line into a typed value. Commands are plain structs, a program with subcommands is a
`union` of commands, and attributes describe names, help text and validation. A `main` that takes
`std::cli::commands<T>` receives the command line already parsed:

```djinn
import std::sys;
import std::cli;

enum OptimizationLevel { None, Basic, Full }

[Command(name: "build", shortName: "b", description: "Builds the project")]
struct BuildCommand {
    [Argument(shortName: "t", description: "The target", env: "TOOL_TARGET")]
    optional<i32> target;

    [Argument(name: "optimization", shortName: "O")]
    optional<OptimizationLevel> level;

    [Argument(name: "output", index: 0, description: "Where the artifacts go")]
    str outputPath;                 // required positional

    str cacheDir = "build/";        // --cache-dir, optional because it has a default

    [Range(min: 1, max: 64), Argument(shortName: "j")]
    i32 jobs = 4;
}

[Command(name: "clean", shortName: "c", aliases: "rm")]
struct CleanCommand {
    optional<i32> target;
}

[Program(name: "tool", version: "1.0.0", description: "An example tool")]
union CliCommands {
    Build(BuildCommand),
    Clean(CleanCommand),
}

unsafe i32 main(std::cli::commands<CliCommands> commands) {
    if (commands.value is Build build) {
        Console.writeSync("building into {} with {} jobs\n", build.outputPath, build.jobs);
        return 0;
    }
    if (commands.value is Clean clean) {
        return 0;
    }
    return 0;
}
```

```text
$ tool build out -O full -j 8
$ tool b out --cache-dir=tmp/
$ tool rm
$ tool --help
$ tool build --help
$ tool help build
```

`std::cli` is native only (`[Platform(native)]`).

## Typed `main`

`main` may take exactly one parameter of type `std::cli::commands<T>`. The compiler turns it into a `main` that parses
the process arguments first:

- `--help`, `-h`, `help <command>` and `--version`/`-V` print and exit with code `0`.
- A usage error (unknown option, missing value, invalid value, …) prints the message and the usage line on the standard
  error and exits with code `2`.
- Otherwise your `main` runs with the parsed value.

The return type may be `i32` or `void`. Any other parameter list on `main` is error `E2015`.

The value is in `commands.value`; `commands.program` is the program name. Without a typed `main`, parse explicitly:

```djinn
commands<CliCommands> parsed = commands<CliCommands>.from_process();   // prints and exits on errors

result<commands<CliCommands>, CliError> checked = commands<CliCommands>.parse_process();
if (checked is Error error) {
    return Cli.report(error);   // prints help or the error, returns the exit code
}
```

`commands<T>.parse(args)` parses a given `arr<str>` (handy in tests).

## Commands

- `T` a **struct**: the program has a single command; its fields are the arguments.
- `T` a **union**: each variant whose payload is a struct is a subcommand. A variant whose payload is another union of
  commands is a nested group (`tool remote add …`).
- The command name is `[Command(name: …)]`, or the variant name in kebab case.
- `shortName` and `aliases` (comma separated) add more names; `hidden: true` leaves a command out of the help.
- `[Program(name, version, description)]` on `T` sets what `--help` and `--version` show.

## Arguments

Every field is an argument. Without `[Argument]` it is an option named after the field in kebab case
(`cacheDir` → `--cache-dir`).

| `[Argument(...)]` field | Meaning |
|---|---|
| `name` | The long name (`--name`) |
| `shortName` | The short name (`-n`) |
| `description` | The help text |
| `index` | A positional argument at that place (`0` is the first) |
| `env` | The environment variable read when the argument is not given |
| `stdin` | An `input` field reads the standard input when not given and stdin is not a terminal |
| `count` | An integer counting how many times the flag is given (`-vvv`) |
| `rest` | An array taking every remaining value and everything after `--` |
| `aliases` | More long names, separated by commas |
| `hidden` | Leave the argument out of the help |
| `deprecated` | A warning printed when the argument is used |
| `prompt` | Ask for a missing required value when stdin and stdout are terminals |
| `valueName` | The placeholder in the help (`--output <PATH>`) |

An argument is **required** unless it has a default, is a `bool` flag, a `count`, an `array`, `rest`, an `optional<T>`,
or an `input` with `stdin: true`.

Values are looked up in this order: command line, `env` variable, standard input (`input` with `stdin`), interactive
prompt, field default, then a missing-required error.

### Value types

| Type | Accepted values |
|---|---|
| `str`, `string` | Any text |
| `i8` … `i64`, `u8` … `u64` | Integers, checked against the type's range and `[Range]` |
| `f32`, `f64` | Floating-point numbers |
| `bool` | A flag: `--release`, `--no-release`, `--release=false` |
| Enum without payloads | A variant name, case-insensitive, kebab case accepted (`--level full`) |
| `optional<T>` | `T`, or empty when not given |
| `array<T>` | Repeated options (`-I a -I b`) or the trailing positionals |
| `std::cli::input` | A file path, or `-` for the standard input |

### Syntax

```text
--name value    --name=value    -n value    -nvalue
-abc            (combined flags)
-vvv            (a count)
--no-flag       (a bool set to false)
--              (everything after it goes to the `rest` array)
-               (a value: the standard input for an `input`)
```

## Validation

```djinn
[Range(min: 1, max: 64)] i32 jobs = 4;                 // inclusive range
[Exclusive(group: "mode")] bool release;               // not together with
[Exclusive(group: "mode")] bool debug;                 // another of the same group
```

Errors suggest the closest name: unknown options, commands and enum values print `did you mean '…'?`.

## Input from files and stdin

```djinn
[Command(name: "count")]
struct CountCommand {
    [Argument(index: 0, stdin: true, description: "The file to read ('-' for the standard input)")]
    input source;
}

result<string, CliError> text = command.source.read_all();
```

`input.is_stdin()` tells where the text comes from; `input.is_given()` whether the argument was given.

## Help and colors

`--help` lists the usage line, the commands, the positional arguments and the options with their defaults, environment
variables, possible values and ranges. Output is colored when it goes to a terminal, and plain when it goes to a file or
a pipe, when `NO_COLOR` is set or `TERM=dumb`. `CLICOLOR_FORCE=1` or `--color=always` forces colors and `--color=never`
turns them off.

`std::sys::Terminal` exposes the same checks: `Terminal.is_tty(fd)`, `Terminal.color_enabled(fd)` and
`Terminal.interactive(fd)`.

Prompts use [Spectre](/docs/std/spectre): a list to pick from for an enum, a text prompt otherwise.

## Exit codes

| Code | When |
|---|---|
| `0` | `--help`, `--version` |
| `1` | An I/O error reading an `input` |
| `2` | A usage error |

`CliError.exit_code()` returns it and `CliError.message()` the text.
