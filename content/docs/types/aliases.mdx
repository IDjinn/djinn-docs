---
title: Type Aliases and Opaque Types
---

`struct Name : base;` gives a type a second name. Writing `opaque` before the base declares a type of its own instead:
it has the representation of the base, but the compiler keeps the two apart.

```djinn
import std::types;

struct FILE : void*;                    // transparent: FILE is void*
struct Window : transparent void*;      // the same, said explicitly
struct Handle : opaque void*;           // a type of its own over a void*

i32 main() {
    bool same = is_same<FILE, void*>();      // true
    bool other = is_same<Handle, void*>();   // false
    bool hidden = is_opaque<Handle>();       // true
    return 0;
}
```

`opaque` and `transparent` are contextual words: they mean this only between `:` and a type, so a type, field or
variable can still be called `opaque` (`struct Named : opaque;` names a type called `opaque`).

## Transparent

A transparent alias (with or without the word) is the type it names: every conversion, operator and method of the base
works on it, and `is_same` answers `true`.

```djinn
struct Duration : transparent i64;

i64 elapsed(Duration first, i64 micros) {
    Duration left = first - micros;   // the operators of i64
    return left;
}
```

## Opaque

An opaque type converts to and from its base only through a cast, so a handle cannot be passed where a different handle
or a raw `void*` is expected by mistake:

```djinn
struct Handle : opaque void*;
struct Fd : opaque i32;

extern "C" {
    void* open_device();
    void close_device(void* device);
}

Handle open() {
    unsafe {
        return (Handle)open_device();    // void* -> Handle needs the cast
    }
}

void close(Handle handle) {
    unsafe {
        close_device((void*)handle);     // Handle -> void* too
    }
}
```

| Rule | Code |
|---|---|
| A value of the base where the opaque type is expected, or the other way round, without a cast (literals included: `Fd f = 3;`) | `E3095` |
| Any operator other than `==` and `!=` between values of the same opaque type (or `null`, for a pointer): cast to the base first | `E3096` |
| The base is not an integer, float, `bool` or non-nullable pointer (`char`, enums, structs, `T?` and refinements are not) | `E3097` |
| `opaque` or `transparent` on a struct with interfaces or type parameters | `E3098` |

The value is the same at run time: a cast between an opaque type and its base costs nothing. Two opaque types over the
same base are different types too, and an overload on the opaque type is distinct from one on its base.

## Members

An alias written with `opaque` or `transparent` can have a body with methods and constants. For an opaque type they belong to that type alone; for a
transparent alias they are added to the type it names (the methods of `Duration` below are methods of every `i64`).

```djinn
struct Duration : transparent i64 {
    const i64 PER_MILLI = 1000;

    public static Duration from_millis(i64 value) => value * Duration.PER_MILLI;

    public i64 as_millis() => this / Duration.PER_MILLI;
}

struct Fd : opaque i32 {
    public static Fd none() => (Fd)(0 - 1);

    public bool valid() => (i32)this >= 0;
}
```

The body is the same as `impl Name { ... }`, which also works on an alias. It holds no fields: the representation is
the base.

## With a predicate

A [refinement type](/docs/types/refinements) is already a type of its own, and converts to its base implicitly. With
`opaque` it does not: `struct Positive : opaque u32 where value > 0;` is built with `(Positive)x` or `(Positive!)x` and
read back with `(u32)p`, and it has only `==` and `!=`. `transparent` keeps the default.
