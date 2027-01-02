---
title: Ownership
---

Every type has a category that decides what `T b = a;` does and when its resources are released. The compiler derives
the category from the type, so there is nothing to annotate.

| Category | Assignment `b = a` | Examples |
|---|---|---|
| Trivial | Copies. `a` stays valid. | integers, floats, `bool`, pointers, `str`, `arr<T>`, structs made only of trivial fields |
| Value | Moves. `a` is no longer usable. | `string`, `array<T>`, `map`, any struct that implements `Disposable`, or holds a field that does |

A struct is Trivial when none of its fields needs disposal and it does not implement `Disposable`. Adding a `Disposable`
field to a Trivial struct turns it into a Value.

```djinn
struct Point { i32 x; i32 y; }

Point a = { 1, 2 };
Point b = a;        // copy
i32 sum = a.x + b.x;
```

## Disposable

A type that owns a resource implements `Disposable`. The compiler calls `disposable()` when the owning variable goes out
of scope, in reverse order of declaration.

```djinn
import std::types::constraints;

struct File : Disposable {
    i32 handle;

    public void disposable() {
        close(this.handle);
    }
}

i32 main() {
    File first = { .handle = open("a.txt") };
    File second = { .handle = open("b.txt") };
    return 0;
}   // second is closed, then first
```

A struct without its own `disposable()` releases its `Disposable` fields, last field first.

### When the call happens

- At the end of the block that declares the variable.
- Before `return`, `throw` and an error propagated with `try`.
- On `break` and `continue`, for the variables declared inside the loop body.
- When the variable is assigned again: the previous value is disposed first.
- When a field of a struct is assigned again (`this.items = ...`, `box.item = ...`): the previous value is disposed first.
  The first assignment inside a constructor, and into a field of a local declared without an initializer or reached
  through another pointer, does not dispose anything, because the field may not hold a value yet.

### Moves

A move transfers the responsibility to the destination, so the source is not disposed.

```djinn
File a = { .handle = open("a.txt") };
File b = a;         // a is moved, only b is disposed
```

A local is moved when it initializes a variable, is assigned to a variable, a field or an index, is returned, is used as a
field value in a struct initializer or as the payload of a union variant, or is passed by value to a function, including
when it is wrapped into an `optional<T>` parameter. Using it afterwards is error `E5001`. Assigning to it again
re-initializes it.

### Explicit calls and moving out of places

`disposable()` runs only from the compiler. Calling it by hand (`x.disposable()`, `this.items.disposable()` inside
`disposable()`) is error `E5007`: the end-of-scope drop and the field drop glue would run it a second time.

A value that needs disposal cannot be moved out of a field, an element or a pointer (`Handle h = box.item;`,
`consume(*p)`): its owner would dispose it again. This is error `E5008`. Read the field you need, restructure so the
value is moved as a whole, or use `unsafe` code, where the check is off.

### Unions

A union (an enum with a payload, such as `optional<T>` or `result<T, E>`) never disposes what it holds. Disposal is the
job of whoever takes the payload out.

```djinn
optional<File> open_log() {
    File log = { .handle = open("log.txt") };
    return optional::Value(log);   // log moves into the union, it is not closed here
}

void archive(File taken) { }       // owns its argument and closes it

i32 main() {
    optional<File> found = open_log();
    if (found is Value file) { i32 handle = file.handle; }   // reading leaves the payload in found
    if (found is Value taken) { archive(taken); }            // moves the payload out and consumes found
    return 0;
}
```

A name bound by `is` or by a `switch` arm refers to the payload. Reading it changes nothing. Moving it (passing it by
value, storing it, returning it, putting it into another variant) hands the value to the new owner and moves what was
matched with it:

- a local becomes moved, so using it again is error `E5001` until it is assigned again. This also holds when the union
  is nested in another one.
- a field, an element or a pointer cannot be moved from, so it is error `E5008`.
- a temporary (`if (open_log() is Value file)`) has no other owner, so nothing else happens.

A payload that is never taken out is not disposed. To release it, move it into a local or pass it by value. The rule
applies to payloads that need disposal; matching an `optional<i32>` or `optional<str>` consumes nothing.

### Initialization

A field whose type needs disposal must have a value before the struct can be dropped:

- a struct initializer must give every such field a value (`E5009` otherwise);
- a constructor must assign every such field with a statement at the top of its body, before any `return` (`E5009`).

### Parameters

A parameter of a Value type owns its argument: the caller moves the value in, and the function disposes it at the end
unless it moves it on (returns it, stores it in a field, passes it along). To only look at a value, take a `str` or a
pointer instead. Extern functions, operators and property accessors only borrow their parameters, so calling them does
not move the argument.

Like in Rust, the disposal is decided at compile time. A drop flag is only generated for a variable that is moved or
declared without an initializer; every other variable is disposed with a plain call.

## Cloneable

`Cloneable<T>` is the interface for an explicit deep copy:

```djinn
struct Buffer : Disposable, Cloneable<Buffer> {
    i8* data;
    size length;

    public Buffer clone() { /* allocate and copy */ }
    public void disposable() { free(this.data); }
}

Buffer b = a.clone();
```

## Standard library

`array<T>`, `map<Key, Value>` and `string` implement `Disposable`, so they free their memory at the end of the scope and
no longer need a `destroy()` call.

`string` always owns a heap buffer: `string s = "abc"` copies the literal. `str` is a view and can point to static
memory, so a literal typed `str` allocates nothing and a `string` can be viewed as a `str` without a copy.

`str` belongs to the core library, so comparing (`==`, `!=`, `switch`), indexing, `str.view(data, length)` (unsafe),
`slice(start, length)`, `startsWith`, `endsWith`, `str.Empty` and `toCString()` work without the standard library too.

```djinn
str view = "abc";           // static, no allocation
string owned = "abc";       // heap copy, freed at the end of the scope
string joined = owned + owned;   // operators borrow their operands
```

## Limits

- Passing through a property setter, an operator or an extern function does not move the value.
- Temporaries that are never stored in a variable are not disposed.
- A payload left inside a union is not disposed, even when the union is a local that goes out of scope.
- A union copied whole out of a field, an element or a pointer is not tracked.
- A value moved into a container, or into a field of an existing variable, is not tracked.
- A field assigned through a raw pointer, or a field of a local declared without an initializer, does not dispose its
  previous value, and a local declared without an initializer is never disposed after only its fields were assigned.
- Manual `free` or `__djinn_free` of memory that a `Disposable` also releases is not detected: the compiler cannot see
  what an extern call or a raw pointer owns.
- A `Disposable` constructed by a generic instance whose `disposable()` is never instantiated is skipped.
- Variables declared in the initializer of a `for` live until the end of the enclosing block.
- A coroutine cancelled while suspended does not dispose its locals.

## Borrows

`T* p = &x;` borrows `x` until `p` leaves scope. While the borrow is live, `x` cannot be assigned or moved, and a second
borrow of a `mut` variable is an error. Only a declaration initialized directly with `&x` is tracked.

### Moving or assigning a borrowed owner

With the `lifetimes` feature, a borrow that was followed through calls and fields also ends when its owner is moved or
assigned, because the memory it looks at may be freed. Using it afterwards is error `E5003`:

```djinn
array<i32> a = array<i32>();
slice<i32> view = a.as_slice();
eat(a);                  // 'a' is moved
i32 first = view[0u];    // error: 'view' borrows 'a', which was moved or assigned since
```

A `Disposable` struct with a pointer field borrows what was stored in it, even when no lifetime is written, so it cannot
be returned while it points at a local (`E5006`).

Locals are disposed in the reverse order of their declarations. A value whose `disposable()` uses something it borrows
must be declared after it:

```djinn
struct Lease : Disposable {
    pool* home;
    i8* block;
    public void disposable() { unsafe { this.home.release(this.block); } }
}

mut Lease lease = first;
pool blocks = pool(64u, 4u);
lease = { .home = &blocks, .block = blocks.acquire() };
// error E5006: 'lease' borrows 'blocks', which ends before 'lease' is disposed: declare 'blocks' first
```

A container that keeps an `allocator` borrows the arena or pool behind it, so it cannot outlive that source (`E5006`):

```djinn
array<i32> make() {
    arena region = arena(64u);
    unsafe {
        array<i32> made = array<i32>(allocator.from_arena(&region));
        return made;     // error: cannot return a view of a local variable: 'region' ends with the function
    }
}
```

### Methods that change the value

A container that grows may move its elements, and `arena.reset()` hands its memory out again. A method says that it changes
its value with `mut`, and after the call the views and pointers into that memory cannot be used:

```djinn
unsafe {
    mut array<i32> list = array<i32>();
    list.push(1);
    slice<i32> view = list.as_slice();
    list.push(2);
    i32 first = view[0u];   // error: 'view' borrows 'list', which was changed since
}
```

This is the language feature `mutable-this`. It is on from language 0.16; before that, turn it on in `djinn.proj`, next to
`lifetimes`:

```yaml
language-features: ['lifetimes', 'mutable-this']
```

With it, whatever is changed has to be declared `mut` (`E5014`): the variable, the pointer parameter, or the method that
changes `this`.

```djinn
struct Counter {
    i32 value;

    public mut void add() {
        this.value = this.value + 1;
    }
}

void twice(mut Counter* counter) {
    counter.add();
    counter.add();
}
```

Taking more memory is not a change, so `arena.alloc` and `pool.acquire` do not end the pointers handed out before.
`arena.reset_to(mark)` ends all of them, also the ones older than the mark: take those again after it.

### One pointer that writes

The language feature `exclusive-pointers`, on from language 0.16, asks the same of local pointers: writing through one needs
`mut T*` (`E5014`), and the write ends the other pointers to that value (`E5003`).

```djinn
mut owner<Point> point = owner<Point>({ .x = 1, .y = 2 });
mut Point* first = point.get();
Point* second = point.get();
first.x = 5;
i32 x = second.x;   // error E5003: 'first' changed it
```

Take the second pointer after the write, or read through the first. Pointers that only read can share a value, and pointers
to different fields do not disturb each other. The compiler does not follow pointers read from a field or an element, and
`unsafe` code is exempt.

## Memory sources

`arena` and `pool` implement `MemorySource` (`alloc`, `resize`, `release`), so code can take either of them through a type
parameter `where S : MemorySource`. `allocator<'a>` chooses the heap, an arena or a pool at run time.

## owner

`owner<T>` (namespace `std::memory`) is a unique owner of one heap value. It is a Value, so it moves, and it is
`Disposable`: at the end of its scope the owned value is disposed first (when `T` needs it) and then the memory is freed.

```djinn
import std::memory;

owner<Point> boxed = owner<Point>({ .x = 3, .y = 4 });
Point* point = boxed.get();   // borrow, valid while boxed is alive
```

### new

`new T()` allocates a value on the heap. With the language feature `owned-new`, on from language 0.16, it gives an
`owner<T>`, so nothing has to free it:

```djinn
owner<Point> point = new Point();
mut Point* at = point.get();
at.x = 4;
```

`owner<T>.into_raw(value)`, in `unsafe` code, gives the pointer up: you free it with `delete`. Before 0.16 `new` gives a `T*` that
only `delete` frees. A local pointer cannot be used after `delete`, or after a function such as `__djinn_free` freed it
(`E5001`).

## shared

`shared<T>` (namespace `std::memory`) is a reference-counted owner. The count is atomic, so handles can be released from
different threads. `clone()` returns a new handle and increments the count; each handle is a Value and releases one
reference at the end of its scope. When the last handle goes away, the value is disposed and the memory is freed.

The counter and the payload share one heap block. `clone()` raises the count with a compare-and-swap loop and panics if
the count is already zero, so a released block is never resurrected.

### Memory ordering

Every `atomic<T>` operation is [sequentially consistent](https://llvm.org/docs/Atomics.html#sequentiallyconsistent), which is stronger than the acquire/release protocol a reference
count needs. The decrement that drops the last reference therefore synchronizes with every earlier release of the other
handles, so the payload is destroyed after all their writes are visible. `references()` is a snapshot: it is stale when
it returns and must not drive a decision.

### Sharing handles between threads and coroutines

A handle is a Value with one owner. Give every thread or coroutine its own handle with `clone()` before it starts, and let
each one release its handle when it ends; this is safe from any thread. What is not safe is one handle that several
threads read and release at the same time (a handle in a shared variable): `clone()` assumes its source is alive for the
whole call, and the language has no `Send`/`Sync` to enforce that. A handle may cross an `await`, and the coroutine may
resume on another thread.

`get()` is `unsafe` and returns a plain pointer, but a pointer declared as `T* p = handle.get();` borrows `handle`: moving
or releasing the handle while `p` is in scope is error `E5003`. A pointer that is copied or stored elsewhere is not
tracked.

```djinn
import std::memory;

shared<Config> first = shared<Config>({ .level = 2 });
shared<Config> second = first.clone();   // references() == 2
```

## Views

`str` and `arr<T>` are Trivial views: copying one copies a pointer and a length, not the data. A view initialized from an
owning value (`str view = text;`, or a method that returns a view such as `text.slice(1, 3)`) borrows it. The owner is not
moved, but it cannot be moved, reassigned or returned while the view is in scope (`E5003`), and a view of a local cannot be
returned from its function (`E5006`).

```djinn
string text = "hello";
str view = text;
string other = text;   // error: cannot move 'text' while it is borrowed by 'view'
```
