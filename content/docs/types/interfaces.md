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

An `impl` with nothing to add needs no body, and one `impl` can list several interfaces and types:

```djinn
impl Named, Sized for Pet, Toy;
```

A number of the language can also be declared like a struct. `struct i32 : IIntegral;` is the same as `impl IIntegral for i32;`.

## Extending an interface

An interface can extend others. A type that implements it implements them too:

```djinn
interface Named {
    i32 id();
}

interface Ranked : Named {
    i32 rank();
}
```

## Default methods

A method with a body is a default. A type that does not write the method gets it:

```djinn
interface Shape {
    i32 sides();
    i32 corners() => this.sides();
}

struct Square : Shape { i32 sides() => 4; }              // corners() is 4
struct Star : Shape { i32 sides() => 10; i32 corners() => 5; }
```

## The implementing type

A type parameter with no argument stands for the type that implements the interface. By convention it is called `TSelf`:

```djinn
interface Copyable<TSelf> {
    TSelf copy() { return (TSelf)this; }
}

struct Point { i32 x; }
impl Copyable for Point;   // copy() returns a Point
```

`(TSelf)this` is the value itself. For an [opaque type](/docs/types/aliases) the result is still opaque.

## Constants

A constant is computed for each type, and a type can replace it:

```djinn
interface Shape<TSelf> {
    const i32 SIDES = 4;
    const i32 DOUBLE = TSelf.SIDES * 2;
}

struct Square : Shape { }                           // Square.DOUBLE is 8
struct Hexagon : Shape { const i32 SIDES = 6; }     // Hexagon.DOUBLE is 12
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
