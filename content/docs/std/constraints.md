---
title: Constraints
---

## Overview

Constraints are interfaces defined in `std::types::constraints` that enable generic type bounds. They are used with `where` clauses to restrict what types can be used as generic parameters.

```djinn
import std::types::constraints;
```

## Interfaces

### Hashable

Requires a type to produce a hash value. Used extensively by collections (`array<T>`, `map<Key, Value>`, `arr<T>`).

```djinn
interface Hashable {
    u64 hash();
}
```

All primitive types (`i8` through `u64`, `f32`, `f64`), `str`, `string`, and `arr<T>` implement `Hashable` by default.

### Comparable<T>

Requires a type to support ordering comparisons.

```djinn
interface Comparable<T> {
    i32 compare<O>(O other);
}
```

Returns a negative value if less, zero if equal, positive if greater.

### Equatable<T>

Requires a type to support equality via the `==` operator.

```djinn
interface Equatable<T> {
    operator == (T left, T right) -> bool;
}
```

Implemented by default for `str`, `string`, and `arr<T>`. To use a C string as a key, convert it with `str.fromC(pointer)`.

### INumber, ISigned, IIntegral, IFloat

What the numbers have in common. Every integer and floating-point type implements `INumber`; `IIntegral` is for the
integers, `IFloat` for the floating-point types, and `ISigned` for the ones that can be negative.

```djinn
T largest<T>(T a, T b) where T : INumber {
    return a.max(b);
}
```

| Interface | Members |
|---|---|
| `INumber` | `min`, `max`, `clamp`, `abs`, `sign`, `isBetween`, `isZero`, `isPositive`, `isNegative` |
| `IIntegral` | `isEven`, `isOdd`, `isPowerOfTwo`, `countOnes`, `leadingZeros`, `trailingZeros`, `rotateLeft`, `rotateRight`, `ZERO`, `ONE`, `BITS`, `MIN_VALUE`, `MAX_VALUE` |
| `IFloat` | `sqrt`, `lerp`, `round`, `floor`, `isInteger`, `isNear`, `isNaN`, `ZERO`, `ONE` |

```djinn
i32 port = 70000.clamp(1, 65535);   // 65535
bool even = 4.isEven();             // true
f64 side = 9.0.sqrt();              // 3.0
```

A struct that declares the operators can implement them too, and gets the methods: `impl INumber for Money;`.

### Addition<T>

Requires a type to support the `+` operator.

```djinn
interface Addition<T> {
    operator + (T left, T right) -> T;
}
```

### IFormatable<T>

Requires a type to format itself, usually into a `string`. It is declared in the core, so it needs no import.

```djinn
interface IFormatable<T> {
    T format();
}
```

`string_builder.append_formatted<T>(T value) where T : IFormatable<string>` appends what a value formats to:

```djinn
struct Point : IFormatable<string> {
    i32 x;
    i32 y;

    string format() {
        return $"({this.x}, {this.y})";
    }
}

mut string_builder out = string_builder();
Point p = { .x = 1, .y = 2 };
out.append_formatted(p);   // (1, 2)
```

### IFormatInto

Requires a type to write itself into a `string_builder`, without allocating a string of its own. It is in
`std::text`.

```djinn
interface IFormatInto {
    void format_into(string_builder* out);
}
```

`string_builder.append_into<T>(T value) where T : IFormatInto` calls it; prefer it to `append_formatted` when the text
goes straight into a builder.

```djinn
struct Pair : IFormatInto {
    i32 a;
    i32 b;

    void format_into(string_builder* out) {
        out.append_i64((i64)this.a);
        out.append_char(':');
        out.append_i64((i64)this.b);
    }
}

mut string_builder out = string_builder();
Pair pair = { .a = 1, .b = 2 };
out.append_into(pair);   // 1:2
```

### Serializable<TOut>

Requires a type to convert itself into a serialized form.

```djinn
interface Serializable<TOut> {
    TOut serialize();
}
```

## Using Constraints

Constraints are applied with `where` clauses on generic types:

```djinn
constexpr struct array<T> : Hashable, Disposable
where T : Hashable, Equatable {
    // T must implement Hashable and Equatable
}

constexpr struct map<Key, Value> : Disposable
    where Key : Hashable, Equatable;
    where Value : Hashable, Equatable
{
    // Key and Value must implement both Hashable and Equatable
}
```

`arr<T>` in `std::types` has the same bounds (`where T : Hashable, Equatable`).
