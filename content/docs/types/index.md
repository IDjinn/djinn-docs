---
title: Type System
---

## Built-in Types

Check [types](/docs/std/built-in-types) details

| Type | Description |
|---|---|
| [`i(N)`](/docs/std/built-in-types#integers) | Integer's type |
| [`u(N)`](/docs/std/built-in-types#unsigned-integers) | Unsigned integer's type |
| [`bool`](/docs/std/built-in-types#booleans) | Boolean type |
| [`arr<T>`](/docs/std/built-in-types#arrays) | Array slice |
| [`str`](/docs/std/built-in-types#strings) | String slice |
| [`T*`](/docs/std/built-in-types#pointers) | Pointer type |

## Defined Types

You can define your own types using keyword `struct`

```djinn
struct User {
    string name;
    i32 age;
    // ...
}
```

All fields can be described with `modifiers`, then `type` and finally their `name` 

## Generic Types

A generic struct can have any number of generic types, they must be compile-time known. When compiled, it creates each type its own
morphilized struct

```djinn
struct Repository<TEntity, TKey> {
    DatabaseConnection connection;

    public TEntity getById(TKey id) { 
        //.. do work 
    }
}
```

## Transparent Types

A transparent type wraps a primitive with its own type identity. Each transparent type is unique at compile time — `c_result` is **not** the same as `i32`, even though the generated code is identical. This gives you stronger type checking (e.g. when binding C libraries) without any runtime cost.

```djinn
struct c_result : i32;
struct bool : i1;
```

You can also implement methods on transparent types, just like regular structs. The compiler lowers them to the underlying primitive in the generated code, so there is zero overhead.

## Object Boxing

The `std::types::object` type represents a boxed value that carries both the data and its type information at runtime.

```djinn
struct TypeInfo {
    i32 id;
    i32 size;
    i8* name;
    u8 kind;
    u8 flags;
    void* equals;
    void* hasher;
}

struct object : Hashable {
    TypeInfo* type;
    void* data;
}
```

`TypeInfo` stores the type's numeric id, byte size, name string, and a `kind` discriminator. The `object` struct holds a pointer to its `TypeInfo` and a `void*` to the actual data.

`==` and `hash()` of an `object` look at the value: texts by their content (a `str`, a `string` and a literal with the same text are equal), numbers, pointers and enums of the same type by theirs, and a struct or a union by its own `operator ==` and `hash()`. A struct without `operator ==` is equal only to itself.

### When is boxing used?

Boxing happens automatically in two cases:

- **Variadic functions** — all arguments passed to variadic parameters are boxed, so you can inspect their type at runtime
- **`object` variables or parameters** — assigning any value to an `object` variable or passing it to an `object` parameter triggers automatic boxing

```djinn
i32 foo(object obj) {
    printf("object kind: %d\n", obj.type.kind);
    printf("hash: %d\n", obj.type.hash());
    printf("name: %s\n", obj.type.name);
}

void main() {
    object bar = "hello world";
    foo(bar);
}
```

Output:
```
object kind: 3
hash: 983072202
name: std::types::object
```

Through the `TypeInfo` pointer you can query the kind, name, and hash of any boxed value at runtime.

### Type Kind

The `kind` field allows the runtime to read and format values without unboxing them. The kind values are:

| Kind | Type |
|------|------|
| `0` | Integer (`i8`..`i64`, `u8`..`u64`) |
| `1` | Float (`f32`, `f64`) |
| `2` | Pointer (`i8*`, strings) |
| `3` | Struct |

Combined with `type.size`, the runtime can cast `void* data` to the correct pointer type and read the value directly — no unboxing needed.

```djinn
unsafe void inspect(object obj) {
    if (obj.type.kind == 0 && obj.type.size <= 4) {
        i32* val = (i32*)obj.data;
        printf("integer: %d\n", *val);
    } else if (obj.type.kind == 1) {
        f64* val = (f64*)obj.data;
        printf("float: %g\n", *val);
    } else if (obj.type.kind == 2) {
        i8* val = (i8*)obj.data;
        printf("string: %s\n", val);
    }
}
```

## Pointer conversions

A pointer converts implicitly only to a pointer of the same element type, to `void*`, or from `void*`. Any other `T*` to `U*` needs an explicit cast (error `E3054`).

A pointer, including `null`, never converts to a number, `bool` or enum implicitly. Passed as a function, method or constructor argument or as a union variant payload it is error `E3054`; stored in a variable or field, returned or passed to a `fn` value it is error `E3053`. Cast it to an integer type to get the address, and compare it with `null` to get a `bool`:

```djinn
void log(i64 address) { }
void report(bool found) { }

i32 main() {
    i32 value = 1;
    i32* pointer = &value;
    log((i64)pointer);          // log(pointer) is error E3054
    report(pointer != null);    // report(pointer) is error E3054
    return 0;
}
```

Safe code may read through a `T*`, so building one from a pointer that promises less memory needs `unsafe` (error `E3052`): from `void*`, from a raw pointer (`ptr`, `ptr<T>`), or from a pointer to another element type, cast or implicit. Casts between integers of the same width (`i8*` to `u8*`) and conversions to `void*` or to a raw pointer stay safe. Arguments of `extern` functions are exempt from the implicit rule.

Turning a byte pointer into text also needs `unsafe`: the implicit conversion from `i8*` to `str` or `string`, a cast `(str)p`, and `$"{p}"`. The text is read up to a NUL byte the pointer may not have.

The `data` of an `arr<T>`, and its `ptr()`, are raw pointers: an empty or zeroed array has nothing behind them, so reading through them needs `unsafe`. Index the array itself in safe code. `str.data` and `string.data` are raw pointers too.

A `T*` does not start as null in safe code: a variable without a value, a zeroed or partial initializer and a constructor that leaves a `T*` field out need `unsafe`. Give a value, or declare it `T*?`.

The methods of `str`, `string`, `arr<T>`, `slice<T>` and the other std collections trust their pointer and length, so building one field by field, changing a field or taking its address needs `unsafe`. Mark a struct of your own with `[UnsafeFields]` to ask the same.

A string literal converts to `str`, `string`, `i8*`, `ptr<i8>` or `void*`, and never to a pointer of another type. When both `str` and a pointer overload exist, `f("text")` picks `str`. A `str` or `string` does not decay to a pointer; call `.toCString()` to get a null-terminated copy.

## Casting a pointer to `bool` or a number

`(bool)p` compares the pointer with `null`: it is `true` for any address, nullable pointers (`T*?`) included. It is the same test as `if (p != null)`.

A pointer cannot be cast to a floating-point type (`f16`, `bf16`, `f32` or `f64`): that is error `E3073`. To work with the address as a number, cast it to an integer first.

```djinn
f64 as_number(void* p) {
    bool present = (bool)p;
    if (!present) {
        return 0.0;
    }
    return (f64)(u64)p;
}
```

## Fallback with `??`

`a ?? b` gives the value of `a`, or `b` when `a` is empty or `null`. The fallback converts like a function argument to the value type of the left side:

```djinn
i32 main() {
    i64? stored = null;
    i64? cached = null;
    i32 narrow = 5;
    i64 result = stored ?? cached ?? narrow;    // the i32 fallback widens to i64
    i32? small = null;
    i32 wrong = small ?? result;                // error E3054: an i64 does not narrow
    return (i32)result;
}
```

- A fallback of the same nullable type as the left side keeps the result nullable, so `a ?? b ?? 0` chains.
- A narrowing or lossy conversion, a pointer given for a number, a number given for a pointer, a pointer of another type and a value of an unrelated type are error `E3054`.
- A nullable pointer takes a pointer of the same element type, nullable or not, or `null`.

## Unions, inline arrays and array literals

A union with payloads (`optional<T>`, `result<T, E>`) and an inline array `T[N]` convert implicitly only to their own
type, so reading one as something else is error `E3054`. `T?` also takes a `T`, and a literal written there is typed as
`T`. Copy an inline array element by element, and read a union with `switch`, `is`, `??` or `try`.

Every element of an array literal converts to the element type. When the type is inferred, numbers widen to the widest
element of the same kind and signedness (`[1, big]` with an `i64` is an `arr<i64>`), and unrelated types make an
`arr<object>`.

## Unsafe pointer operations

Indexing a pointer (`p[i]`, read or write) and pointer arithmetic (`p + i`, `p - i`, `++`, `--`, `+=`, `-=`), on `T*` and raw pointers alike, are unsafe operations: they need an `unsafe` block or an `unsafe` function, otherwise error `E3052`. A pointer does not carry the bounds of the memory it points into, so the compiler cannot check them. Use `str`, `arr<T>` or `slice<T>` for sequences in safe code. Comparing pointers is safe.

`*p + 100` adds to the value `p` points at and stays safe; `*(p + 100)` moves the pointer and needs `unsafe`.

Casting an integer to a pointer, including the literal `0` as in `(T*)0`, is also unsafe. To say "no pointer" in safe code, declare the type as `T*?` and use `null`.

```djinn
i32 first(i32* values) {
    unsafe {
        return values[0];
    }
}
```
