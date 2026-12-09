---
title: Structs
---

## Declaration

Structs group related data into a single type:

```djinn
struct Point {
    i32 x;
    i32 y;
}
```

### `struct mut`

`struct mut` makes every field mutable by default, so the fields do not need a `mut` each:

```djinn
struct mut Cursor {
    i32 row;
    i32 column;
}
```

When every field of a struct is declared `mut` one by one, the compiler reports warning `E6007` and suggests `struct mut` instead.

## Field Defaults

A field can have a default value, used when an initializer leaves the field out:

```djinn
struct Options {
    str output = "build/";
    i32 jobs = 4;
    Level level = Level::Full;
    bool verbose;
}

Options a = { .jobs = 8 };    // output "build/", level Full, verbose false
```

A default must be a compile-time constant (a literal, a constant expression, or an enum variant without a payload),
otherwise the compiler reports error `E3099`. Generic structs cannot have field defaults yet (also `E3099`).

Reflection marks fields that have a default (`FieldInfo` flag `FIELD_DEFAULT`), and `TypeInfoExt.defaults` points to
an instance holding every default.

## Initialization

### Brace Initializer (positional)

```djinn
Point p = { 10, 20 };
```

### Designated Initializer

```djinn
Point p = { .x = 10, .y = 20 };
```

### Constructor

```djinn
struct Point {
    i32 x;
    i32 y;

    Point(i32 x, i32 y) {
        this.x = x;
        this.y = y;
    }
}

Point p = Point(10, 20);
```

Constructor arguments convert like function call arguments, with or without `new`: between numbers only a wider type of
the same kind converts implicitly, and anything that could lose information needs an explicit cast (error `E3054`).
A [pointer given as a number](/docs/types#pointer-conversions) is error `E3054` too.

```djinn
i64 wide = 10;
Point q = Point((i32)wide, 20);   // Point(wide, 20) is error E3054
```

## Field Access

Access fields with the dot operator:

```djinn
i32 main() {
    Point p = { .x = 5, .y = 15 };
    return p.x + p.y;  // 20
}
```

## Methods

Methods are defined inside the struct body. They access fields through `this`:

```djinn
struct Rectangle {
    i32 width;
    i32 height;

    i32 area() {
        return this.width * this.height;
    }

    // Expression body (arrow syntax)
    i32 perimeter() => (this.width + this.height) * 2;
}
```

## Static Methods

Static methods don't have access to `this`:

```djinn
struct Math {
    public static i32 max(i32 a, i32 b) {
        if (a > b) {
            return a;
        }
        return b;
    }
}

i32 main() {
    return Math.max(10, 20);  // 20
}
```

## Heap Allocation

Use `new` to allocate on the heap:

```djinn
User me = new User(1, 25);
```

## Transparent Types

A struct that inherits from a primitive type creates a zero-cost wrapper (newtype pattern):

```djinn
struct size : u32;
struct c_result : i32;
struct bool : i1;
```

The compiler differentiates `size` from `u32` for type safety, but the generated code is identical.

## Properties

Structs can define computed properties with `get` and `set`:

```djinn
struct Temperature {
    f64 celsius;

    f64 fahrenheit {
        get => this.celsius * 1.8 + 32.0;
    }
}
```
