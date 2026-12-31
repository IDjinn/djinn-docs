---
title: Generics
---

## Generic Structs

Structs can be parameterized with one or more type parameters:

```djinn
struct Box<T> {
    T value;

    Box(T v) {
        this.value = v;
    }

    public T get() {
        return this.value;
    }
}

i32 main() {
    Box<i32> b = Box<i32>(42);
    return b.get();  // 42
}
```

### Multiple Type Parameters

```djinn
struct Pair<K, V> {
    K key;
    V value;
}

i32 main() {
    Pair<i32, i32> p = { .key = 42, .value = 100 };
    return p.key + p.value;  // 142
}
```

## Monomorphization

Generics are monomorphized at compile time. Each unique instantiation (e.g., `Box<i32>`, `Box<i64>`) generates a separate struct and method set. There is no runtime cost.

## Type Arguments

Type arguments of a call or a literal are inferred from `T`, `T*`, `Box<T>`, `T?` (given a `T` or a `T?`) and `T[N]`
(the element and the length). `null` infers nothing. Each parameter is declared once (`E3003`), a call gives at most one
explicit argument per parameter (`E3004`), and a member of a generic type cannot be `void` (`E3048`) or hold its own type
by value (`E4003`).

An `impl` of a generic type names its parameters, distinct names and not types: an `impl` for one set of arguments is not
supported (`E3006`).

```djinn
struct Box<T> {
    T value;
}

impl Box<T> {
    public T get() {
        return this.value;
    }
}
```

### Overflow modes

An [overflow suffix](/docs/types/numbers#overflow-modes) on a type argument is part of the instance: `Box<i32s>`,
`Box<i32w>` and `Box<i32>` are different types, and the fields and methods of each compute the way its argument says.
This holds for every generic type, `arr<u32w>`, `optional<i32s>` and `task<i32s>` included, so assigning one instance to
another is an error (`E3054`).

```djinn
struct Total<T> {
    T sum;

    public T add(T value) {
        return this.sum + value;
    }
}

i32 main() {
    Total<i32s> total = { .sum = 2147483000 };
    return total.add(10000) == 2147483647 ? 0 : 1;   // saturates
}
```

The mode is inferred from the arguments of a generic function, also through `Box<T>` and `T?` parameters. It belongs to
declarations written as the parameter itself (`T value`): an element read through `[]` or `*` takes none.

## Generic Unions

Unions take type parameters. Enums cannot carry a payload, so a generic variant with data is a `union`:

```djinn
union optional<T> {
    Empty(),
    Value(T)
}

optional<i32> x = optional<i32>::Value(42);
```

See [Enums](/docs/types/enums) for more details.

## Generic Constraints

Type parameters can be constrained with interfaces using `where`:

```djinn
interface IValue {
    i32 getValue();
}

struct Container<T> where T : IValue {
    T item;
}
```

Only types that implement `IValue` can be used as `T`. Types that don't satisfy the constraint produce a compile error:

```djinn
struct MyItem : IValue {
    i32 data;
    i32 getValue() { return this.data; }
}

struct Plain { i32 x; }

Container<MyItem> ok = { .item = { .data = 42 } };   // ok
Container<Plain> err = { .item = { .x = 1 } };        // error: Plain does not implement IValue
```

### Multiple Constraints

A type parameter can require multiple interfaces:

```djinn
interface IReadable {
    i32 read();
}

interface IWritable {
    void write(i32 val);
}

struct Store<T> where T : IReadable, IWritable {
    T backend;
}
```

`T` must implement both `IReadable` and `IWritable`. Implementing only one produces a compile error.

### Constraints on Multiple Parameters

Use separate `where` clauses joined by `;`:

```djinn
interface IHashable {
    i32 hash();
}

interface ISerializable {
    i32 serialize();
}

struct Map<K, V> where K : IHashable; where V : ISerializable {
    K key;
    V value;
}
```

### Constraints on Unions

`where` clauses work on unions too:

```djinn
interface IValue {
    i32 getValue();
}

union Wrapper<T> where T : IValue {
    Some(T),
    None()
}
```

### Constraints on Interfaces

Generic interfaces can constrain their own type parameters:

```djinn
interface IEquatable {
    i32 equals();
}

interface ISortable<T> where T : IEquatable {
    void sort();
}
```

### Constraints with Implements

A struct can have both a `where` clause on its generic parameters and implement interfaces:

```djinn
interface IContainer {
    i32 size();
}

interface IValue {
    i32 getValue();
}

struct TypedBox<T> where T : IValue : IContainer {
    T item;
    i32 count;

    i32 size() { return this.count; }
}
```

## Checking at the Definition

The body of a generic struct, `impl` block, function or method is checked where it is declared, even when nothing instantiates it.

A member missing from a type that does not depend on the parameters is an error (`E3017` for a field, `E3027` for a method):

```djinn
struct Inner {
    i32 value;
}

struct Outer<T> {
    Inner inner;
    T item;

    void broken() {
        this.inner.nope();   // E3027: Inner has no 'nope'
    }
}
```

On a parameter with `where` bounds, a member that neither the bounds nor any type implementing all of them has is `E3074`:

```djinn
interface Named {
    i32 name_length();
}

i32 touch<T>(T value) where T : Named {
    return value.size;       // E3074: no type implementing Named has 'size'
}
```

A `where` bound must name an interface (`E3007`), also in a generic that nothing uses.

A type implements a bound when it declares the interface or has a member of every name the interface requires. If one such type has the member, the body is accepted and each instance is checked with its own argument.

A parameter without bounds has no members, as nothing is known about its type:

```djinn
i32 touch<T>(T value) {
    return value.missing();  // E3074: T has no 'where' bound
}
```

A type argument that does not satisfy a bound is `E3005` where it is chosen, and the bodies of that instance are not checked:

```djinn
i32 label<T>(T value) where T : Named {
    return value.name_length();
}

label(43);                   // E3005: 'i32' does not satisfy the constraint 'where T : Named' of 'label'
```

### In Libraries

Building a library checks the generic bodies it declares: with such an error no `.djlib` is written. A program that uses the library does not check those bodies again at their declaration, only the instances it makes. The `where` bounds are kept in the library and apply to the type arguments of the program.

## Nested Generics

Generic types can be nested as type arguments:

```djinn
struct Pair<K, V> {
    K key;
    V value;
}

struct Wrapper<T> {
    T data;
    i32 id;
}

i32 main() {
    Wrapper<Pair<i32, i32>> w;
    return 0;
}
```

## Generic Return Types

Functions can return generic structs:

```djinn
struct Pair<K, V> {
    K key;
    V value;
}

Pair<i32, i32> makePair(i32 k, i32 v) {
    return { .key = k, .value = v };
}

i32 main() {
    auto p = makePair(5, 10);
    return p.key + p.value;  // 15
}
```

## Constant Parameters

A template parameter can stand for a constant, as non-type template parameters do in C++. An untyped parameter takes a
type or a constant; a typed one (`i32 N`, `bool ON`, `Color C`) takes only a constant of that type. The type of a typed parameter must be an integer, `bool`, `char` or an enum: `str N` is error `E3082`.

```djinn
struct Array<T, N> {
    T[N] data;          // an inline array: N values held in the struct itself
}

struct Ring<T, u8 CAPACITY> {
    T[CAPACITY] items;
    mut i32 count;
}

i32 main() {
    Array<i32, 5> numbers = {};
    Ring<f64, 8> recent = {};
    return 0;
}
```

A constant argument is a literal, a `constexpr` global, a struct constant or enum variant (`Flag<Color::Red>`), or a
parenthesized constant expression, which may call `constexpr` functions. In a call to a generic function a plain constant
name goes after a type argument (`count<i32, LANES>()`) or in parentheses (`shade<(LANES)>()`), since `a < b` alone is a
comparison:

```djinn
constexpr i64 cells(i64 n) {
    return n * n;
}

struct Matrix<i32 N> {
    i32[(cells(N))] data;   // Matrix<5> holds 25 values
    i32[(N * 2)] edges;
}
```

Inside an instance the parameter is its constant: it folds like a literal (`for (mut i32 i = 0; i < N; ...)`), sizes
arrays and is passed on to other templates (`Holder<T, (N + 1)>`). Using it as a type is an error (E3079), so is giving
a type to a typed parameter (E3080) or a value that does not fit it (E3078). The constant is inferred from the arguments
of a generic function like a type is:

```djinn
i64 total<T, i32 N>(Array<T, N>* values) {
    return N;
}
```

`Name<args>.member(...)` calls a static member of an instance: `Array<i32, 4>.filled(0)`. A template that
instantiates itself without end stops at 256 levels (E3084).

### Default Arguments

A parameter can have a default, used when the argument is left out. It can name the parameters before it:

```djinn
struct Box<T = i32> { T value; }
struct Pair<A, B = A> { A first; B second; }

Box number = { .value = 5 };        // Box<i32>
Pair<i64> pair = { .first = 1, .second = 2 };
```

With a type of its own for the option, a constant reads well at the call and picks a branch at compile time:

```djinn
struct config : bool;

i32 sum<config opt = (config)false>(i32 a, i32 b) {
    if constexpr opt { return a + b + 1; }
    return a + b;
}

sum(1, 2);                  // 3
sum<(config)true>(1, 2);    // 4
```

A call to a generic function infers a parameter first; the default is for what the arguments do not say. A parameter
after one with a default needs a default too, unless a call infers it. A parameter of an interface has no default (E3082).

### Inline arrays

`T[N]` is an array held inside the value (a field, a local, a template argument), copied with it. It is built with `{}`
(all zeros) or an array literal of exactly N values. Indexing is checked: a constant index outside the array is a
compile error (E3057) and any other index is checked at run time (R10010, which the optimizer drops once the index is
proven). An element can only be changed through a `mut` holder, and the elements must be trivially copyable (E3081 for
`string[4]`: use `arr<T>` or a `List` for values that own memory). Because it is copied as a whole, one type holds at
most 4096 values in inline arrays (E3081): larger buffers also belong in `arr<T>` or `List<T>`.

## Type Questions

`if constexpr` checks only the branch it takes, so generic code can have one branch per kind of type. `std::types`
answers the questions at compile time:

```djinn
import std::types;

i32 describe<T>(T value) {
    if constexpr is_integer<T>() {
        return 1;
    } else if constexpr is_float<T>() {
        return 2;
    } else {
        return 3;
    }
}
```

The functions wrap the intrinsics `type_trait(T, name)` and `same_type(A, B)`:

| Function | True for |
|---|---|
| `is_integer`, `is_signed`, `is_unsigned`, `is_float`, `is_number` | the numbers of that kind (`is_signed` includes floats) |
| `is_bool`, `is_char` | `bool`, `char` |
| `is_pointer` | any pointer |
| `is_struct`, `is_enum`, `is_array` | structs; enums; inline arrays |
| `is_copyable` | values that are copied, not moved |
| `is_same<A, B>` | the same type |

Variadic templates (`Tuple<Types...>`) are not supported yet.

## Diagnostics

| Code | Meaning |
|---|---|
| `E3003` | a type parameter is declared twice |
| `E3004` | a call gives more explicit type arguments than the function has parameters |
| `E3005` | a type argument does not satisfy its `where` bound |
| `E3006` | an `impl` of a generic type does not name its parameters |
| `E3007` | a `where` bound does not name an interface |
| `E3017` | unknown field, also in a generic body that does not depend on `T` |
| `E3027` | unknown method, also in a generic body that does not depend on `T` |
| `E3074` | a member that no bound of the parameter provides |
| `E3078` | a constant does not fit its typed parameter |
| `E3079` | a constant parameter is used as a type |
| `E3080` | a type is given to a typed parameter, which takes only a constant |
| `E3081` | an inline array is too large, or its elements are not trivially copyable |
| `E3082` | a typed constant parameter has a type other than integer, `bool`, `char` or enum |
| `E3083` | `type_trait` names an unknown trait |
| `E3084` | a template instantiates itself more than 256 levels deep |
| `E4003` | a generic type holds its own type by value |
