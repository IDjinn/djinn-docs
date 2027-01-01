---
title: Attributes
---

Attributes provide metadata to the compiler about how code should be compiled. They are placed in square brackets before declarations.

## Syntax

```djinn
[AttributeName]
[AttributeName(value)]
[AttributeName(key = value)]
[AttributeName(key: value)]
[AttributeName(value1, key = value2)]
```

Attributes use PascalCase naming and support positional and named arguments. A named argument is written `key = value`
or `key: value`; both mean the same. Values can be integers, floats, strings, or booleans.

## Defining Attributes

Attributes are defined in `std/sys/intrinsics.djinn` using the `attribute` keyword:

```djinn
// Without fields:
attribute ForceInline(AttributeTarget.Function | AttributeTarget.Method);

// With fields:
attribute Align(AttributeTarget.Struct | AttributeTarget.Field | AttributeTarget.Parameter | AttributeTarget.Function | AttributeTarget.Method) {
    i32 value;
}

// Compiler-filled attribute (transparent to caller):
attribute Location(AttributeTarget.Field | AttributeTarget.Parameter | AttributeTarget.Variable) {
    str fileName;
    i32 line;
    i32 column;
    str expression;
}
```

The targets are `Function`, `Method`, `Struct`, `Field`, `Parameter`, `ReturnValue`, `Variable`, `Loop`, `Switch`,
`Interface`, `Statement` and `All`.

The `attribute` keyword is a contextual keyword — valid only at top-level declarations.

A field of an attribute can have a default, used when the attribute leaves the argument out:

```djinn
attribute Argument {
    str name;
    i32 index = -1;
}

[Argument(name: "output")]   // index is -1
```

Your own attributes are read at runtime through [reflection](/docs/advanced/reflection): each `FieldInfo.attrs[i].payload`
points to the attribute's values. [`std::cli`](/docs/std/cli) is built this way.

## Function / Method Attributes

### `[ForceInline]`

Forces the compiler to always inline the function at call sites:

```djinn
struct Math {
    [ForceInline]
    public static i32 add(i32 a, i32 b) {
        return a + b;
    }
}
```

### `[NoInline]`

Prevents the compiler from inlining the function:

```djinn
struct Debug {
    [NoInline]
    public static void log(i8* msg) {
        printf("%s\n", msg);
    }
}
```

### `[NoReturn]`

Marks a function that never returns (e.g., abort, infinite loop):

```djinn
struct Util {
    [NoReturn]
    public static void abort() {
        while (true) {}
    }
}
```

### `[Hot]` / `[Cold]`

Optimization hints for branch prediction. `[Hot]` marks frequently called functions, `[Cold]` marks rarely called ones:

```djinn
struct Handler {
    [Hot]
    public static void fast_path(i32 x) {
        // called frequently
    }

    [Cold]
    public static void error_handler(i32 code) {
        // rarely called
    }
}
```

### `[NoSync]`

Marks a function that does not synchronize with other threads:

```djinn
[NoSync]
i32 pure_compute(i32 x) {
    return x * x + 1;
}
```

### `[NoUnwind]`

Marks a function that never throws. Applied implicitly to all Djinn functions since Djinn has no exception mechanism.

### `[WillReturn]`

Guarantees the function will always return (no infinite loops):

```djinn
struct Math {
    [WillReturn]
    public static i32 abs(i32 x) {
        if (x < 0) { return -x; }
        return x;
    }
}
```

### `[NoRecurse]`

Marks a function that does not call itself directly or indirectly.

## Struct Attributes

### `[Align(N)]`

Specifies memory alignment for a struct. On a function or method it sets the alignment of the function itself (`N` must be a power of two):

```djinn
[Align(16)]
struct Vec4 {
    f32 x;
    f32 y;
    f32 z;
    f32 w;
}
```

### `[intrinsic]`

Marks a struct as compiler-intrinsic. Its fields are populated by the compiler at compile time:

```djinn
[intrinsic] constexpr struct Platform {
    bool Windows;
    bool Linux;
    bool MacOs;
}
```

### `[Deprecated(message = "...")]`

Marks a declaration as deprecated with an optional message:

```djinn
[Deprecated(message = "use ApiV2 instead")]
struct OldApi {
    public static void call() {}
}
```

### `[Obsolete("message", version: "...")]`

Warns (`E6033`) at every use of a function, method, struct, field or variable that should no longer be used. The message
and the version are optional. The version is a `std::util::Version` written as a text:

```djinn
[Obsolete("use add", version: "0.16")]
i32 plus(i32 a, i32 b) => a + b;

i32 total = plus(1, 2);   // E6033: 'plus' is obsolete since 0.16: use add
```

What is marked can still use itself. `Obsolete` is declared in `std::util`.

### `[Issue("id", "description", "url")]`

Points at the issue that a declaration or a statement is about. Only the id is required; `description` and `url` are
`str?`. It is declared in `std::util`:

```djinn
[Issue("327", url: "https://github.com/IDjinn/djinn/issues/327")]
void workaround() { }
```

The VS Code extension shows the issue on hover. With the setting `djinn.issues.showState` (off by default) it also asks
`api.github.com` whether a GitHub issue or pull request is open, closed, merged or a draft, and writes it after the
attribute.

### `[Experimental("message")]`

Warns (`E6034`) at every use of something that may still change. Whoever accepts the risk writes
[`[Suppress(E6034)]`](#suppresse6034) there.

### `[MustUse("reason")]`

Warns (`E6035`) when the result of a call is dropped. On a struct it covers every function that returns one:

```djinn
[MustUse("it says whether the file was saved")]
bool save(str path) { ... }

save("a.txt");             // E6035
bool saved = save("a.txt");
```

### `[Suppress(E6034)]`

Hides warnings and hints, by code, in what comes after it: a declaration, a statement or an expression. It takes several
codes and a `reason`. An error cannot be suppressed.

```djinn
[Suppress(E6034, reason: "we test it on every build")]
i32 whole_function() { ... }

[Suppress(E6034)] i32 a = fresh();          // this statement
i32 b = fresh() + [Suppress(E6034)] fresh();  // the second call only
```

### `[AllowFallthrough]`

The arms of a [`switch`](/docs/basics/control-flow) statement do not run on into the next one. With this attribute before
the `switch`, all of them do, until a `break`:

```djinn
[AllowFallthrough]
switch (level) {
    case 3: enable_trace();
    case 2: enable_debug();
    default: enable_errors();
}
```

### `[Assume(condition)]`

Says that a condition holds where a value starts to exist: a parameter, a local variable, or the `result` of a function.
The compiler uses it as after [`assume`](/docs/std/instrinsic), so a pointer needs no more tests:

```djinn
i32 age([Assume(person != null)] Person*? person) {
    return person.age;
}

[Assume(result != null)]
Person*? current() { ... }
```

A debug build checks the condition and stops with `R10013`. In a release build a false one is undefined behavior. A call
that is known to break it, such as `age(null)`, is an error (`E7020`).

### `[TailCall(mode)]` and `[AsyncElision(mode)]`

Control an optimization for one function:

| Attribute | Optimization |
|-----------|--------------|
| `[TailCall]` | The recursion of the function runs in constant stack: each call replaces the frame of its caller |
| `[AsyncElision]` | An `async` function that never suspends is [compiled as a plain function](/docs/async/async-await) |

| Mode | Meaning |
|------|---------|
| `on` | Required: an error (`E8008`) with the reason when it is not possible. The same as writing no mode |
| `warn` | Asked for: a warning (`E6036`) with the reason when it is not possible, and the code compiles the normal way |
| `off` | Turned off for this function |
| `default` | The compiler decides, as without the attribute |

```djinn
[TailCall]
i64 sum(i64 n, i64 total) {
    if (n == 0) { return total; }
    return sum(n - 1, total + n);      // constant stack, also without optimization
}

[TailCall]
i64 factorial(i64 n) {                 // E8008: the call is not the whole value of the 'return'
    if (n < 2) { return 1; }
    return n * factorial(n - 1);
}

[AsyncElision(off)]
async task<i32> answer() { return 42; }   // stays a coroutine
```

A tail call can be guaranteed when every call of the recursion is a whole `return f(...)`, or `return await f(...)`, the
functions have the same signature, their parameters and result are numbers, `bool` or `char` of at most 64 bits, and
nothing has to be cleaned up after the call. Methods that use `this` are not supported. JavaScript has no guaranteed tail
calls, so on the web `[TailCall(on)]` is an error and `[TailCall(warn)]` a warning.

`[TailCall(off)]` keeps every frame of the function in stack traces. In an async recursion it also keeps the coroutines,
whose frames are on the heap. `--no-async-elision` wins over `[AsyncElision(on)]`.

### `[Generated]`

Reserved for code the compiler writes. Using or declaring it is an error (`E8007`).

## Parameter Attributes

### `[Location]`

Marks a parameter as compiler-provided. The compiler automatically fills in the source location (file, line, column) of the call site, and the call as it was written. The parameter is **transparent to the caller** — callers don't pass it:

```djinn
struct Debug {
    [ForceInline]
    public static void assert(bool condition, i8* message, [Location] Location sourceLocation) {
        if (unlikely(condition == false)) {
            Debug.assert_fail(message, sourceLocation);
        }
        assume(condition);
    }
}

// Caller only passes 2 arguments — Location is injected by the compiler:
Debug::assert(x > 0, "x must be positive");
```

The `Location` struct contains:
- `str fileName` — source file path
- `i32 line` — line number
- `i32 column` — column number
- `str expression` — the call as it was written, such as `Debug::assert(x > 0, "x must be positive")`; empty for a call
  a macro produced

## `[Llvm(...)]` Escape Hatch

For advanced users, raw [LLVM](https://llvm.org/) attribute strings can be passed directly:

```djinn
struct Util {
    [Llvm("mustprogress")]
    public static i32 compute(i32 x) {
        return x * 2;
    }
}
```

Multiple LLVM attributes can be specified:

```djinn
[Llvm("mustprogress", "nosync")]
i32 pure(i32 x) {
    return x;
}
```

## Implicit Attributes

The compiler automatically applies certain [LLVM attributes](https://llvm.org/docs/LangRef.html#function-attributes) based on language semantics:

| Attribute | Applied To | Reason |
|-----------|-----------|--------|
| [`nounwind`](https://llvm.org/docs/LangRef.html#function-attributes) | All Djinn functions | Djinn has no exception mechanism |
| [`mustprogress`](https://llvm.org/docs/LangRef.html#langref-mustprogress) | Functions proven to finish | No loop, no recursion, no suspension, and every call reaches only such functions |

`mustprogress` lets LLVM assume a function returns or acts observably, so it may remove a call whose result is unused.
The compiler only adds it where it can prove it: a function with a `while`, `do`/`while` or `for` loop, a recursion, a
`spawn`, an `async` body, a call to an `extern` function or to a library function, string interpolation, boxing into
`object`, reflection, or a value that needs `destroy()` never gets it, and neither does any function that calls one of
those. [`willreturn`](https://llvm.org/docs/LangRef.html#langref-willreturn) is never implied, because a panic (overflow, bounds check) ends the process instead of returning;
write `[WillReturn]` yourself when that is what you mean.

## Pointer Promises

These tell the optimizer what it may assume about a pointer, so that it can, for example, move a load out of a loop.

| Attribute | Goes on | Promise |
|-----------|---------|---------|
| `[Dereferenceable(n)]` | `T*` or `ptr` parameter, function result | the first `n` bytes behind it can be read |
| `[DereferenceableOrNull(n)]` | `T*` or `ptr` parameter, function result | the same, or the pointer is `null` |
| `[NoUndef]` | parameter, function result | the value is never undefined |
| `[NoFree]` | pointer parameter | the memory behind it is not freed through it (on a function `[NoFree]` is about the whole body) |

```djinn
i32 sum([Dereferenceable(4)] [Align(4)] i32* value, i32 times) {
    mut i32 total = 0;
    for (mut i32 i = 0; i < times; i++) {
        total += *value;    // the load can be moved before the loop
    }
    return total;
}
```

`n` is a positive literal, and moving loads needs `[Align(a)]` as well. A `Dereferenceable`, `DereferenceableOrNull` or parameter `NoFree` on something that is not a pointer, including a `T*?`, is warned (`E8000`) and ignored.

Nothing checks `Dereferenceable`, `DereferenceableOrNull` or `NoUndef`, and none of these is inferred from `T*`: a false promise is undefined behavior, even when safe code makes the call.

## Attribute Promises

Many attributes are promises to the optimizer, and a false one is undefined behavior. The compiler warns (`W8006`) when it can show that one is false, and `--verify-attrs` turns the warning into an error (`E8006`):

| Attribute | Reported when |
|-----------|---------------|
| `[Const]` | the function reads memory it was given (also a field through `this`) or a mutable global |
| `[NoRecurse]` | a cycle of direct calls leads back to the function |
| `[NoFree]` | it frees or reallocates memory that existed before the call |
| `[NoReturn]` | it can reach a `return`, a `throw` or the end of its body |
| `[ReadOnly]` parameter | the memory behind it is written |
| `[WriteOnly]` parameter | the memory behind it is read |
| `[NonNull]` parameter | `null` is passed for it, or it is tested against `null` |
| `[NonNull]` function | it returns `null` |
| `[Restrict]` parameter | the same pointer is also passed for another pointer parameter of a function that may write |

```djinn
unsafe i32 first([NonNull] i32* value) {
    if (value == null) {      // W8006: the test cannot be true if the promise holds
        return 0;
    }
    return *value;
}

[NoRecurse] i32 count(i32 n) {
    if (n <= 0) {
        return 0;
    }
    return count(n - 1) + 1;  // W8006: it calls itself
}
```

A function that is `[Pure]` or `[Const]` and writes, does I/O or suspends is always an error (`E7003`), with or without the flag.

Only what can be shown is reported: an operation written in the function, or one that every call of a callee performs. No warning is not a proof. Aliases kept in locals, function values, interface calls and the bodies of compiled libraries are not followed, and a `[NoReturn]` function that leaves through a loop or a call that might not come back is accepted.

## Multiple Attributes

Multiple attributes can be stacked on a single declaration:

```djinn
struct Math {
    [ForceInline]
    [Hot]
    public static i32 add(i32 a, i32 b) {
        return a + b;
    }
}
```

## Attribute Reference

| Attribute | Targets | Parameters | LLVM |
|-----------|---------|------------|------|
| `ForceInline` | Function, Method | - | [`alwaysinline`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `Target` | Function, Method | `i8* features` (`"avx2, fma"`) | `"target-features"`; a call from code without them needs `unsafe`, see [SIMD](/docs/std/simd#cpu-features) |
| `Simd` | Function, Method | `i8* operation` | the body is generated as vector code (`std::simd`) |
| `NoInline` | Function, Method | - | [`noinline`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `NoReturn` | Function, Method | - | [`noreturn`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `Hot` | Function, Method | - | [`hot`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `Cold` | Function, Method | - | [`cold`](https://llvm.org/docs/LangRef.html#attr-cold) |
| `NoSync` | Function, Method | - | [`nosync`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `NoUnwind` | Function, Method | - | [`nounwind`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `WillReturn` | Function, Method | - | [`willreturn`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `NoRecurse` | Function, Method | - | [`norecurse`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `Dereferenceable` | Parameter, Function, Method, return value | `i64 bytes` | [`dereferenceable`](https://llvm.org/docs/LangRef.html#attr-dereferenceable) |
| `DereferenceableOrNull` | Parameter, Function, Method, return value | `i64 bytes` | [`dereferenceable_or_null`](https://llvm.org/docs/LangRef.html#attr-dereferenceable-or-null) |
| `NoUndef` | Parameter, Function, Method, return value | - | [`noundef`](https://llvm.org/docs/LangRef.html#attr-noundef) |
| `NoFree` | Parameter, Function, Method | - | [`nofree`](https://llvm.org/docs/LangRef.html#function-attributes) |
| `Align` | Struct, Field, Parameter, Function, Method | `i32 value` | [alignment](https://llvm.org/docs/LangRef.html#attr-align) |
| `intrinsic` | Struct | - | compile-time |
| `NoMangle` | Function, Struct | - | skip mangling |
| `Deprecated` | All | `str message` | - |
| `Issue` | All | `str id`, `str? description`, `str? url` | - |
| `Obsolete` | Function, Method, Struct, Field, Variable | `str message`, `Version version` | - |
| `Experimental` | Function, Method, Struct, Field, Variable | `str message`, `Version version` | - |
| `MustUse` | Function, Method, Struct | `str reason` | - |
| `Suppress` | declarations, statements, expressions | warning codes, `reason` | - |
| `AllowFallthrough` | `switch` | - | - |
| `Assume` | Parameter, Variable, Function, Method | a condition | [`llvm.assume`](https://llvm.org/docs/LangRef.html#llvm-assume-intrinsic) |
| `TailCall` | Function, static method | `default`, `on`, `off`, `warn` | [`musttail`](https://llvm.org/docs/LangRef.html#i-call), `"disable-tail-calls"` |
| `AsyncElision` | Function, static method | `default`, `on`, `off`, `warn` | - |
| `Llvm` | Function, Method | `str attr` | raw passthrough |
| `Location` | Field, Parameter, Variable | - | compiler-injected caller info |
| `Reflect` | Struct | - | generates `TypeInfoExt` |
