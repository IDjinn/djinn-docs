---
title: Interfaces
---

## Defined Types

Interfaces define contracts which a `struct` requires to implement. To define interface, use
the keyword `interface` preceding it name.

```djinn
interface User {
    string name;
    i32 age;
}
```
An interface can share its name with a struct. The struct names the interface after the colon, and the
two do not clash:

```djinn
interface User {
    string name;
    i32 age;

    bool isOnline();
}

struct User : User{
    string name;
    i32 age;

    bool isOnline(){
      return true;
    }
}
```
## Implementing with `impl`

Methods can be added after the struct with an `impl` block. `impl Interface for Type` also declares that the type conforms, and the compiler checks the fields and method signatures:

```djinn
interface Named {
    string name();
}

struct Pet { string label; }

impl Named for Pet {
    string name() => label;
}
```

`impl` works on structs, enums and primitives, so you can add methods to `i32` or implement an interface for it:

```djinn
impl Hashable for u64 {
    u64 hash() => this;
}
```

## Generic interfaces

Interfaces can take type parameters and declare operators:

```djinn
interface Comparable<T> {
    i32 compare(T other);
}

struct Version : Comparable<Version> {
    i32 major;

    i32 compare(Version other) => major - other.major;
}
```

They are used as constraints on generics (`where T : Comparable<T>`). See [Generics](/docs/types/generics) and [Constraints](/docs/std/constraints).

## Limits

There is no interface-typed value and no dynamic dispatch. An interface name is not a type: using it as the type of a parameter, a variable or a return value is error `E3001` (unknown type). Use a `where` constraint on a type parameter instead (see [Generics](/docs/types/generics)). Interfaces are checked at compile time and resolved statically, so generic code is monomorphized per type.

```djinn
interface Named {
    i32 name_length();
}

i32 total<T>(T item) where T : Named {   // ok: a constraint
    return item.name_length();
}

i32 total(Named item) {                  // error E3001: 'Named' is not a type
    return item.name_length();
}
```
