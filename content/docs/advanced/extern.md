---
title: Extern & FFI
---

## Extern Functions

Use `extern "C"` to declare C functions that can be called from Djinn:

```djinn
extern "C" {
    i32 printf(i8* format, ...);
    i32 puts(i8* s);
    void* malloc(size_long size);
    void free(void* ptr);
}
```

These are linked at compile time against the C standard library.

### Visibility

Who can call an extern depends on its keyword and on `--strict-externs`:

| Declaration | Visible to |
|---|---|
| `extern "C" { ... }` | Without `--strict-externs`: every file. With it: the file that declares it. |
| `public extern "C" { ... }` | Every file that sees its namespace. |
| `internal extern "C" { ... }` | Every file of the same namespace only. |

```djinn
namespace app::net;

public extern "C" {
    i32 getpid();
}
```

Without `--strict-externs`, an extern is visible everywhere and the keyword does not change that. The externs of
the core library are always visible. The standard library uses `public extern`.

## Redeclaring an Extern

Declaring the same extern function twice (for example `strlen`, which the standard library already declares) is allowed when the declarations match: it only reports a warning (`E6002`) and the first declaration is kept. A redeclaration with a different return type, different parameter types or a different variadic flag is an error (`E3003`). Pointer types are compared by ABI, so `void*`, `i8*` and `ptr<i8>` count as the same type.

## Runtime Allocators

The runtime exports two allocators that trap on out-of-memory instead of returning `null`:

| Function | Memory |
|---|---|
| `__djinn_alloc(size)` | Uninitialized, like `malloc`. Use it for buffers that are written before they are read (copies, text). |
| `__djinn_alloc_zeroed(size)` | Zeroed, like `calloc`. `new` and array literals use it, so there is no need to `memset` the result. |

Both are released with `free` (or `__djinn_free`). The compiler marks them as allocators for [LLVM](https://llvm.org/)
([`allockind`](https://llvm.org/docs/LangRef.html#function-attributes), [`allocsize`](https://llvm.org/docs/LangRef.html#function-attributes), [`noalias`](https://llvm.org/docs/LangRef.html#noalias)), wherever they are declared, so at `-O1` and above a zero fill right after
`__djinn_alloc_zeroed` is removed and an allocation whose result is never used can be dropped.
In optimized builds, a block of `__djinn_alloc` or `__djinn_alloc_zeroed` is placed on the stack, and its `__djinn_free`
removed, when its size is a constant of at most 512 bytes (2048 per function), it is not allocated in a loop and its
address never leaves the function. Such a block is not counted by the allocation statistics. Builds with a sanitizer keep
every block on the heap.
`__djinn_malloc` is the old name of `__djinn_alloc_zeroed` and stays exported only for code built by an older compiler.

## Calling Extern Functions

Extern functions are called like regular Djinn functions:

```djinn
extern "C" {
    i32 printf(i8* format, ...);
}

i32 main() {
    printf("Hello %s! Answer: %d\n", "World", 42);
    return 0;
}
```

## Variadic Functions

C variadic functions (like `printf`) are supported with `...`:

```djinn
extern "C" {
    i32 printf(i8* format, ...);
    i32 sprintf(i8* buf, i8* format, ...);
}
```

## Compile-time Externs

`constexpr`, `const` (the same) or `consteval` before an extern function say that the compiler can run it at compile
time. A `consteval` one can only be called there. The compiler runs the `f64` functions of the C math library, `strlen`
and `strcmp`:

```djinn
extern "C" constexpr f64 sqrt(f64 x);

constexpr f64 ROOT = sqrt(2.0);
```

These replace the `[Foldable]` attribute, which is obsolete.

## Math Library

C math functions are available through extern declarations:

```djinn
extern "C" {
    f64 sqrt(f64 x);
    f64 pow(f64 base, f64 exp);
    f32 sqrtf(f32 x);
}
```

## Standard Library

The standard library wraps common extern declarations. Import them directly:

```djinn
import std::types;
import std::libc;

i32 main() {
    printf("Using std::libc\n");
    return 0;
}
```

See [Built-in Types](/docs/std/built-in-types) for the full standard library reference.

## Native errors

`[NativeError(detect = <condition on result>, capture = errno | last_error | return_code)]` on an extern function that
declares `throws(E)` makes a failed call throw `E { .code = <captured> }`, so `try` and `switch` handle it like any
Djinn error. `E` is a struct with an integer field `code`. `errno` is cleared before the call and read right after it;
`last_error` is `GetLastError` on Windows (errno elsewhere); `return_code` uses the returned value.

```djinn
struct OsError {
    i32 code;
}

extern "C" {
    [NativeError(detect = result != 0, capture = errno)]
    i32 remove(i8* path) throws(OsError);
}

unsafe i32 main() {
    return switch remove("missing.txt") {
        Result v -> 0,
        OsError e -> e.code
    };
}
```

A malformed attribute (no `detect`, an unknown `capture`, no `throws`) is `E7012`.
