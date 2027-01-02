---
title: Built-in Types
---

## Boolean

| Type | Underlying type | Size |
|---|---|---|
| `bool` | `u1` | 1 byte |

#### `bool`

Represents a boolean value. `true` or `false`.

## Integers

> `i(n)` and `u(n)` are valid for any bit width `n`. You can create integers of arbitrary size, e.g. `i7`, `u3`, `i256`.

### Signed

| Type | Size | Range |
|---|---|---|
| `i8` | 1 byte | -128 to 127 |
| `i16` | 2 bytes | -32K to 32K |
| `i32` | 4 bytes | -2B to 2B |
| `i64` | 8 bytes | -9.2E to 9.2E |
| `i128` | 16 bytes | -170U to 170U |

### Unsigned

| Type | Size | Range |
|---|---|---|
| `u8` | 1 byte | 0 to 255 |
| `u16` | 2 bytes | 0 to 65K |
| `u32` | 4 bytes | 0 to 4B |
| `u64` | 8 bytes | 0 to 18E |
| `u128` | 16 bytes | 0 to 340U |

### Floating Point

| Type | Size | Precision |
|---|---|---|
| `f32` | 4 bytes | Single precision (IEEE 754) |
| `f64` | 8 bytes | Double precision (IEEE 754) |

### Primitive Constants

All numeric types expose `MAX_VALUE` and `MIN_VALUE` constants. Floating-point types also expose `MIN_POSITIVE` and `EPSILON`:

```djinn
i32 max = i32.MAX_VALUE;   // 0x7FFFFFFF
i32 min = i32.MIN_VALUE;   // 0x80000000
u64 umax = u64.MAX_VALUE;  // 0xFFFFFFFFFFFFFFFF

f64 eps = f64.EPSILON;          // 2.2204460492503131e-16
f32 minPos = f32.MIN_POSITIVE;  // 1.17549435e-38
```

| Type | MAX_VALUE | MIN_VALUE |
|---|---|---|
| `i8` | 127 | -128 |
| `i16` | 32767 | -32768 |
| `i32` | 0x7FFFFFFF | 0x80000000 |
| `i64` | 0x7FFFFFFFFFFFFFFF | 0x8000000000000000 |
| `u8` | 255 | 0 |
| `u16` | 65535 | 0 |
| `u32` | 0xFFFFFFFF | 0 |
| `u64` | 0xFFFFFFFFFFFFFFFF | 0 |

| Type | MAX_VALUE | MIN_VALUE | MIN_POSITIVE | EPSILON |
|---|---|---|---|---|
| `f32` | 3.40282347e+38 | -3.40282347e+38 | 1.17549435e-38 | 1.19209290e-7 |
| `f64` | 1.7976931348623157e+308 | -1.7976931348623157e+308 | 2.2250738585072014e-308 | 2.2204460492503131e-16 |

`char` has constants for the characters that are hard to see or to type: control characters (`NULL`, `TAB`, `LF`,
`CR`, `ESCAPE`, `NEXT_LINE`, ...), spaces (`SPACE`, `NO_BREAK_SPACE`, `IDEOGRAPHIC_SPACE`, ...), the zero-width
characters (`ZERO_WIDTH_SPACE`, `ZERO_WIDTH_JOINER`, `WORD_JOINER`), line breaks (`LINE_SEPARATOR`,
`PARAGRAPH_SEPARATOR`), text direction marks (`RIGHT_TO_LEFT_OVERRIDE`, ...), `BOM` and `REPLACEMENT`.

### Bits and Bytes

`Bits` and `Bytes` are amounts of bits and of bytes. They are [opaque types](/docs/types/aliases): one is not accepted
where the other, or a plain number, is expected.

```djinn
Bits size = i32.BITS;              // 32 bits
Bytes bytes = size.toBytes();      // 4 bytes
u64 number = bytes.count();        // 4
Bytes total = bytes + (Bytes)100;  // 104 bytes
```

### min, max and clamp

Every integer and float type has `min`, `max` and `clamp` as methods:

```djinn
i64 wait = remaining.min(250);        // at most 250
i32 percent = value.clamp(0, 100);
f64 ratio = x.clamp(0.0, 1.0);         // NaN stays NaN
```

For floats `min` and `max` follow the IEEE 754 revision the program selects (see the compiler flags).

### ByteSize

`ByteSize` in `std::sys` is an amount of memory or data, so a limit in KiB is never read as bytes (as `Duration` does
for time). Units are binary: a KiB is 1024 bytes.

| Member | Description |
|---|---|
| `ByteSize.zero()`, `from_bytes(i64)`, `from_kib(i64)`, `from_mib(i64)`, `from_gib(i64)` | `constexpr` |
| `as_bytes() → i64`, `as_kib()`, `as_mib()` | whole units, rounded down |
| `is_zero()` | |
| `==`, `<`, `<=`, `>`, `>=`, `+`, `-` | |

### Size Types

| Type | Alias | Description |
|---|---|---|
| `size` | `u32` | Platform size type |
| `size_long` | `u64` | 64-bit size type |
| `c_result` | `i32` | C interop result type |

## Void

| Type | Description |
|---|---|
| `void` | Represents the absence of a value |

#### `void`

Used as a return type for functions that do not return a value.

## Strings

| Type | Description |
|---|---|
| `str` | String slice (borrowed) |
| `string` | Owned, immutable string |

A `"..."` literal is written on one line: a line break between the quotes is error `E1005`. Write `\n`, or use a `"""`
literal, which keeps the text as it is over several lines.

#### `str`

A reference to a sequence of characters. Contains a pointer to the data and a length.

```djinn
struct str {
    i8* data;
    size length;
}
```

**Methods:**

- `is_empty() -> bool` — returns `true` if length is 0
- `ptr() -> i8*` — returns raw pointer to the data
- `toCString() -> i8*` — `unsafe`; copies the text into a new heap buffer with a trailing null byte. Use it to pass text to C; `ptr()` is not null-terminated. The caller frees the buffer
- `hash() -> u64` — returns a hash of the string content
- `slice(size start, size length) -> str` — returns a sub-slice of the string
- `substring(size start, size length) -> string` — returns a new heap-allocated substring
- `concat(string left, string right) -> string` — concatenates two strings

**Operators:**

- `==` — compares two `str` values by content (only the data, through `Equatable`)
- `+` — concatenates two strings into a new `string`

#### `string`

An immutable string that owns its text. Contains a pointer, a length and a `meta` word with flags. Operations that change text (`+`, `substring`, interpolation) return a new `string`; the bytes of an existing one are never written.

```djinn
struct string {
    i8* data;
    size length;
    u32 meta;
}
```

Bit 0 of `meta` is the *static* flag. A string literal (and an interpolation folded at compile time) assigned to a `string` points at the read-only text in the binary and sets it: no heap allocation, and dispose does not free it. Strings built at runtime have `meta = 0` and free their buffer on dispose. The other bits are reserved (a cached hash is planned).

**Methods:**

- `is_empty() -> bool` — returns `true` if length is 0
- `is_static() -> bool` — returns `true` when the text lives in the binary (a literal) and is not freed
- `ptr() -> i8*` — returns raw pointer to the data
- `toCString() -> i8*` — `unsafe`; copies the text into a new heap buffer with a trailing null byte. Use it to pass text to C; `ptr()` is not null-terminated. The caller frees the buffer
- `length() -> i32` — returns the string length
- `hash() -> u64` — returns a hash of the string content
- `slice(size start, size length) -> str` — returns a sub-slice of the string
- `substring(size start, size length) -> string` — returns a new heap-allocated substring
- `concat(string left, string right) -> string` — concatenates two strings

**Operators:**

- `==` — compares two `string` values by content (only the data, through `Equatable`)
- `+` — concatenates two strings into a new `string` sized exactly for the result

`str` and `string` hash the same text to the same value, so a `map<str, V>` can be looked up with either. The hash
reads the text eight bytes at a time; from 65 bytes on it runs eight independent 64-bit lanes over 64-byte
stripes, a loop the optimizer turns into SIMD multiplies. It is not a `constexpr` function and is not stable across
compiler versions; do not store it.

## Interning

`std::text` has an interner: it keeps one copy of each distinct text and hands out a `symbol`, an 8-byte handle to
that copy. Two symbols from the same interner are equal exactly when their handles are equal, so comparing them never
reads the text, and the hash is stored with the text. Interning pays off when the same texts repeat many times
(tokens, JSON keys, CSV categories); for texts that are mostly unique it costs more time and memory than plain
strings, so it is opt-in.

```djinn
import std::text;

i32 main() {
    interner pool = interner();          // scoped: freed when `pool` goes out of scope
    symbol a = pool.intern("name");
    symbol b = pool.intern("na" + "me");
    // a == b, and a.entry == b.entry
    pool.clear();                        // drops every text; a and b are no longer valid

    symbol shared = interner.shared("name");   // the global interner, lives for the whole program
    interner.clear_shared();
    return 0;
}
```

| API | Description |
|---|---|
| `interner()` | A scoped interner. Its text lives in blocks it owns (4 KiB first, doubling up to 64 MiB); `interner(u64 block_size)` sets the first block size |
| `intern(str) -> symbol` | Returns the symbol of the text, copying it in on first use |
| `contains(str) -> bool` | Whether the text was interned, without adding it |
| `length() -> u32` | Number of distinct texts |
| `reserved() -> u64` | Bytes held by the blocks and the table |
| `clear()` | Forgets every text and keeps the first block for reuse. Symbols from before become invalid |
| `interner.shared(str) -> symbol` | Interns into the global interner, created on first use and kept until the program ends. Safe to call from several threads (a spin lock guards it) |
| `interner.shared_length()` | Number of texts in the global interner |
| `interner.clear_shared()` | Clears the global interner. Every shared symbol becomes invalid |
| `symbol.text() -> str` | A view of the interned text (null-terminated, so `ptr()` can go to C) |
| `symbol.hash()` | The stored hash, equal to `text().hash()` |
| `symbol == symbol` | Handle comparison for symbols of the same interner; symbols of different interners compare their text |

A symbol is valid while its interner lives and until the next `clear`; like memory from an arena, using it afterwards
is undefined.

## Arrays

| Type | Description |
|---|---|
| `arr<T>` | Array slice |

#### `arr<T>`

A reference to a contiguous sequence of elements of type `T`. Contains a pointer and a length. Requires `T : Hashable`.

```djinn
struct arr<T> : Hashable
where T : Hashable {
    T* data;
    size length;
}
```

**Methods:**

- `is_empty() -> bool` — returns `true` if length is 0
- `ptr() -> i8*` — returns raw pointer to the data
- `hash() -> u64` — computes a hash over all elements

**Operators:**

- `==` — compares two arrays by hash

## Pointers

| Type | Description |
|---|---|
| `T*` | Pointer to T |

#### `T*`

A raw pointer to a value of type `T`. Holds the memory address where the value is stored.

## Reflection

### TypeInfo

```djinn
struct TypeInfo {
    i32 id;
    i32 size;
    i8* name;
    u8 kind;
}
```

Runtime type metadata available via the `typeof` intrinsic. The `kind` field encodes the category; compare it with the constants of `TypeInfoKind`, such as `TypeInfoKind.FLOAT`.

### object

```djinn
struct object : Hashable {
    TypeInfo* type;
    void* data;
}
```

A type-erased value with runtime type information. Used internally by variadic functions to inspect argument types at runtime.

## Enums

### optional<T>

| Variant | Description |
|---|---|
| `Empty()` | No value present |
| `Value(T)` | Contains a value of type T |

```djinn
union optional<T> {
    Empty(),
    Value(T)
}
```

### result<T, E>

| Variant | Description |
|---|---|
| `Ok(T)` | Success, contains the result value |
| `Error(E)` | Failure, contains the error value |

```djinn
union result<T, E> {
    Ok(T),
    Error(E)
}
```
