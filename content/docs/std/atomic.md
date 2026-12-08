---
title: Atomics
---

## Overview

`std::sys` provides `atomic<T>`, `atomic_bool` and `Atomics.fence()`. They are thin wrappers over the
[atomic intrinsics](/docs/std/instrinsic#atomic-operations): every method inlines to a single [LLVM atomic instruction](https://llvm.org/docs/Atomics.html),
with no call into the runtime, so they work the same in native, runtime and JIT builds.

```djinn
import std::sys;

i32 main() {
    atomic<i32> hits = atomic<i32>(0);
    hits.fetchAdd(1);
    if (hits.compareExchange(1, 10)) {
        return hits.load();
    }
    return 0;
}
```

## atomic&lt;T&gt;

`T` is an integer of 8 to 64 bits or a pointer. The arithmetic and bitwise methods need an integer.

| Method | Description |
|---|---|
| `atomic<T>(T initial)` | Creates the value (constexpr). |
| `T load()` | Reads the value. |
| `void store(T value)` | Writes the value. |
| `T exchange(T value)` | Writes the value and returns the previous one. |
| `T fetchAdd(T delta)` | Adds and returns the previous value. |
| `T fetchSub(T delta)` | Subtracts and returns the previous value. |
| `T fetchAnd(T mask)` | Bitwise and; returns the previous value. |
| `T fetchOr(T mask)` | Bitwise or; returns the previous value. |
| `T fetchXor(T mask)` | Bitwise xor; returns the previous value. |
| `bool compareExchange(T expected, T desired)` | Stores desired only when the value equals expected; returns whether it stored. |

## atomic_bool

`atomic_bool` stores one byte and offers `load`, `store`, `exchange` and `compareExchange` with `bool` values.

## Ordering

Every operation is [sequentially consistent](https://llvm.org/docs/Atomics.html#sequentiallyconsistent). `Atomics.fence()` emits a full memory barrier.
