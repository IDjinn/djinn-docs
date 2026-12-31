---
title: Reflection
---

Djinn provides a layered RTTI (Runtime Type Information) system with zero overhead for types that don't use it.

## TypeInfo (Basic)

Every boxed value (`object`) carries a pointer to a `TypeInfo` constant:

```djinn
struct TypeInfo {
    i32 id;      // FNV-1a hash of type name (deterministic)
    i32 size;    // byte size of the type
    i8* name;    // null-terminated type name string
    u8 kind;     // a constant of TypeInfoKind, such as TypeInfoKind.STRUCT
}
```

TypeInfo is generated **on demand** -- only when a value is boxed via `(object)` cast or variadic auto-boxing. Types never boxed have zero overhead.

### The `Type` type

`Type` is a name for `TypeInfo*`. A parameter, variable, field or return value of type `Type` receives `typeof(T)`, and writing only `T` is enough: the compiler turns a type name into `typeof(T)` wherever a `Type` (or `TypeInfo*`) is expected.

```djinn
void describe(Type type) {
    printf("%s
", type.name);
}

describe(typeof(Player));
describe(Player);

mut Type kind = i32;
kind = Player;
```

Rules:

- The conversion applies to arguments, variable initialization, assignment, struct fields and `return`.
- A variable, field or property with the same name wins over the type name; the usual type mismatch error is reported.
- Where a `Type` is not expected, a type name keeps its current error (`undefined variable`).
- Generic instantiations (`array<i32>`) and namespace-qualified names are not converted yet: write `typeof(array<i32>)`.

### Type checking with `is`

```djinn
void handle(object obj) {
    if obj is i32 value {
        // value is extracted and cast to i32
    }
}
```

The `is` expression compares `obj.type.id` at runtime against a compile-time constant.

## TypeInfoExt (Full Reflection)

For richer metadata (fields, methods, attributes), use `[Reflect]` on a struct or enable `reflection-mode: all` in the project file.

```djinn
struct AttributeInfo { i8* name; i8* value; }

struct FieldInfo {
    i8* name;
    i32 typeId;
    u16 offset;
    u8 flags;            // 1=mut
    u8 attrCount;
    AttributeInfo* attrs;
}

struct MethodInfo {
    i8* name;
    void* funcPtr;
    i32 returnTypeId;
    u8 paramCount;
    u8 flags;            // 2=static, 4=async
    u8 attrCount;
    AttributeInfo* attrs;
}

struct TypeInfoExt {
    TypeInfo base;       // embedded (not pointer) -- safe to cast TypeInfoExt* to TypeInfo*
    u16 fieldCount;
    u16 methodCount;
    u8 attrCount;
    FieldInfo* fields;
    MethodInfo* methods;
    AttributeInfo* attrs;
}
```

### Using `[Reflect]`

```djinn
[Reflect]
struct Player {
    mut i32 hp;
    i32 maxHp;
    i8* name;
}
```

The compiler generates a `TypeInfoExt` global for `Player` with field info (names, offsets, typeIds) and method info.

### Reflecting type arguments

`[ReflectTypeArguments]` on a generic struct reflects every type argument it is instantiated with, and every type
reachable from them (fields, variant payloads, pointers, type arguments). The user of the generic does not write
`[Reflect]`:

```djinn
[ReflectTypeArguments]
struct commands<T> { T value; }   // commands<MyCommands> reflects MyCommands and its payloads
```

### Reflection Mode

Control via `.proj` file:

```yaml
compiler:
  reflection-mode: all        # Generate TypeInfoExt for ALL structs
  # reflection-mode: annotated  # Only [Reflect] structs
  # reflection-mode: none       # No reflection (default)
```

Or via CLI:

```bash
djinn --reflect-all main.djinn
djinn --reflect-annotated main.djinn
```

## `[Reflect]` on a parameter

`[Reflect]` also goes on a parameter of a function or lambda. The type of every value passed there is reflected, so it
can be inspected (to serialize it, for instance) without writing `[Reflect]` on the type:

```djinn
void save([Reflect] object input) {
    FieldList fields = input#fields;   // the fields of the value passed: needs 'dynamic-access'
}

i32 count<T>([Reflect] T input) {
    return input#fields.length;        // answered at compile time
}
```

Use a generic parameter when the type is known where the function is called: it costs nothing while the program runs.

## Object literals

Where an `object` is expected, `{ .name = value, ... }` with no type builds a value with those fields:

```djinn
object json = {
    .user = { .name = "Ada", .age = 36, .tags = [{ .id = 1 }] },
    .size = Size { 3, 4 },
};
```

A nested `{ ... }` is another object, an array of them is an `arr<object>`, and a type written before the braces keeps
that type. The field names are fixed at compile time: text read from outside, such as JSON, fills a literal whose shape
the program declares. Values may come from `const` members, `constexpr` globals and `consteval` calls, but the literal is
built while the program runs, so a `const` or `constexpr` object literal is an error.

An `object` cannot be passed to the `...` of a C function such as `printf`, which would read it as whatever the
format says. Print it with `Console.writeLineSync("{}", value)` from `std::sys`, or cast it: `(str)value`.

## Reading through an `object`

Reading properties while the program runs is the language feature `dynamic-access`, off unless it is named:

```yaml
compiler:
  language-features: [dynamic-access]   # or --lang-feature=dynamic-access
```

```djinn
i32 read(object json) throws(InvalidAccessError) {
    str name = try (str)json.user.name;                  // missing or not text: InvalidAccessError
    arr<object> tags = try (arr<object>)json.user.tags;
    return (i32)json.user.age + (i32)tags[0].id;         // without 'try' a failure panics (R10015)
}
```

A cast asks for the exact type of the value: a number is not converted to another width. A type that owns memory cannot
be taken out of the object; read text with `(str)`. `value#fields` lists the fields of what the object holds. The web
target does not support this yet.

## Cross-Module Reflection

TypeInfo and TypeInfoExt globals use `LinkOnceODR` linkage with COMDAT groups. This means:

- Same type compiled in different modules produces identical globals
- The linker deduplicates them (keeps one copy)
- `is` expressions work across module boundaries
- FNV-1a type IDs are deterministic (same name = same ID everywhere)

## Zero-Cost Design

| Scenario | Overhead |
|----------|----------|
| Type never boxed, no `[Reflect]` | **0 bytes** |
| Type boxed (variadics, `object` cast) | **16 bytes** (TypeInfo) |
| Type with `[Reflect]` or `--reflect-all` | **16 bytes + field/method tables** |

TypeInfo globals are only generated when needed. [LLVM's optimizer](https://llvm.org/docs/Passes.html) strips unreferenced globals.
