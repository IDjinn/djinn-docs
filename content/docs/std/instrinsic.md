---
title: Intrinsics
---

## Intrinsics

Intrinsics is any special case which compiler may override or re-write its implementation
based on what is known at that build process. The porpuse is make possible some sort of flexibility
when doing compilation through source code

| Name | Description |
|---|---|
| `sizeof(T)` | Size (in bytes) of type T at compile time. |
| `alignof(size)` | Specifies or queries alignment requirement in bytes (power-of-two multiple). |
| `bitcast()` | Reinterprets the underlying bits of a value as another type of the same size without changing the data. |
| `trap()` | Emits an unrecoverable runtime trap instruction that immediately aborts execution. |
| `debugtrap()` | Emits a breakpoint trap intended for debuggers; stops execution only under debugging. |
| `unreachable()` | Marks code path as impossible; reaching it results in undefined behavior and enables aggressive optimizations. |
| `expect(value, expected)` | Provides branch prediction hint by indicating the expected value of a condition. |
| `likely(bool)` | Marks a branch as likely to be taken (branch prediction hint). |
| `unlikely(bool)` | Marks a branch as unlikely to be taken (branch prediction hint). |
| `assume(bool)` | Says that a condition holds, to djinnc and to LLVM: after `assume(x != null)` the pointer is not null. A false one is undefined behavior. |
| `nameof(x)` | The last name of a variable, member, function or type, as a `str` constant: `nameof(user.age)` is `"age"`. Nothing is evaluated. |
| `typeof(Expression)` | Returns the type of an expression at compile time without evaluating it. |
| `atomic_load(T* address)` | Atomically reads the value ([sequentially consistent](https://llvm.org/docs/Atomics.html#sequentiallyconsistent)). |
| `atomic_store(T* address, T value)` | Atomically writes the value. |
| `atomic_swap(T* address, T value)` | Atomically replaces the value and returns the previous one. |
| `atomic_add / atomic_sub (T* address, T value)` | Atomic read-modify-write; returns the previous value. T must be an integer. |
| `atomic_and / atomic_or / atomic_xor (T* address, T value)` | Atomic bitwise read-modify-write; returns the previous value. T must be an integer. |
| `atomic_cas(T* address, T expected, T desired)` | Stores desired only when the value equals expected; returns whether it stored. |
| `atomic_fence()` | Full memory barrier. |
| `type_trait(T, trait)` | A bool constant: whether T is an integer, signed, unsigned, float, number, bool, char, void, pointer, void_pointer, raw_pointer, nullable, scalar, struct, enum, union, array, function, copyable, disposable, opaque or refined type. For if constexpr in generic code. |
| `same_type(A, B)` | A bool constant: whether A and B are the same type. |

## Atomic operations

The `atomic_*` intrinsics compile straight to LLVM atomic instructions ([`atomicrmw`](https://llvm.org/docs/LangRef.html#i-atomicrmw), [`cmpxchg`](https://llvm.org/docs/LangRef.html#i-cmpxchg), `load atomic`,
`store atomic`, [`fence`](https://llvm.org/docs/LangRef.html#fence-instruction)), all [sequentially consistent](https://llvm.org/docs/Atomics.html#sequentiallyconsistent), so they need no runtime library. `T` is an integer of 8 to 64
bits or a pointer; the arithmetic and bitwise forms take integers only. Anything else is error `E3059`.

```djinn
i32 main() {
    mut i64 counter = 5;
    i64 previous = atomic_add(&counter, 3);
    bool stored = atomic_cas(&counter, 8, 10);
    return (i32)atomic_load(&counter);
}
```

`std::sys` wraps them in [`atomic<T>`](/docs/std/atomic) for code that prefers methods.
