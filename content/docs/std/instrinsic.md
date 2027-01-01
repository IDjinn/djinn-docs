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

## The target and the build

These are constants of the compiler, known at compile time, so `if constexpr` keeps only the branch that applies.

### `Platform`

The system the program is compiled for, read from the target triple. Each member is a `bool`.

| Member | `true` when the target is |
|---|---|
| `Windows` | Windows |
| `Linux` | a Linux kernel, Android included |
| `MacOs` | macOS |
| `Android` | Android |
| `Ios` | iOS |
| `Web` | the web: JavaScript (`--target web`) or WebAssembly (`--target wasm`) |
| `Desktop` | Windows, Linux (not Android) or macOS |
| `Mobile` | Android or iOS |
| `FreeBsd` | FreeBSD |
| `OpenBsd` | OpenBSD |
| `NetBsd` | NetBSD |
| `TvOs` | tvOS, the Apple TV |
| `WatchOs` | watchOS, the Apple Watch |
| `VisionOs` | visionOS, the Apple Vision Pro |
| `Wasi` | WebAssembly with [WASI](https://wasi.dev/); `Web` is also `true` |
| `Apple` | a system from Apple: macOS, iOS, tvOS, watchOS or visionOS |
| `Unix` | Unix-like: Linux, Android, Apple or one of the BSDs |
| `Embedded` | bare metal, with no operating system: a `-none` triple, AVR or MSP430 |

### `Arch`

The processor. Each member is a `bool`. The last column says whether `djinnc` writes an object file for it; for the others it only emits IR (`--emit-ir`).

| Member | `true` when the target is | Triple starts with | Objects |
|---|---|---|---|
| `X64` | [x86-64](https://en.wikipedia.org/wiki/X86-64) | `x86_64`, `amd64` | yes |
| `X86` | [32-bit x86](https://en.wikipedia.org/wiki/IA-32) | `i386` to `i686`, `x86` | yes |
| `AnyX86` | x86 of 32 or 64 bits | (both above) | yes |
| `Arm` | [32-bit ARM](https://en.wikipedia.org/wiki/ARM_architecture_family) | `arm`, `thumb` | no |
| `Arm64` | [AArch64](https://en.wikipedia.org/wiki/AArch64) | `aarch64`, `arm64` | yes |
| `AnyArm` | ARM of 32 or 64 bits | (both above) | 64 bits only |
| `RiscV32` | 32-bit [RISC-V](https://en.wikipedia.org/wiki/RISC-V) | `riscv32` | no |
| `RiscV64` | 64-bit RISC-V | `riscv64` | no |
| `Wasm32` | 32-bit [WebAssembly](https://en.wikipedia.org/wiki/WebAssembly) | `wasm32` | yes |
| `Wasm64` | 64-bit WebAssembly | `wasm64` | no |
| `Mips` | 32-bit [MIPS](https://en.wikipedia.org/wiki/MIPS_architecture) | `mips`, `mipsel` | no |
| `Mips64` | 64-bit MIPS | `mips64`, `mips64el` | no |
| `PowerPc` | 32-bit [PowerPC](https://en.wikipedia.org/wiki/PowerPC) | `powerpc`, `ppc` | no |
| `PowerPc64` | 64-bit [PowerPC](https://en.wikipedia.org/wiki/Ppc64) | `powerpc64`, `powerpc64le` | no |
| `SystemZ` | [IBM z](https://en.wikipedia.org/wiki/Z/Architecture) | `s390x`, `systemz` | no |
| `Sparc` | 32-bit [SPARC](https://en.wikipedia.org/wiki/SPARC) | `sparc`, `sparcel` | no |
| `Sparc64` | 64-bit SPARC | `sparcv9`, `sparc64` | no |
| `LoongArch64` | 64-bit [LoongArch](https://en.wikipedia.org/wiki/Loongson#LoongArch) | `loongarch64` | no |
| `Avr` | [AVR](https://en.wikipedia.org/wiki/AVR_microcontrollers) microcontrollers (Arduino) | `avr` | no |
| `Msp430` | [MSP430](https://en.wikipedia.org/wiki/TI_MSP430) microcontrollers | `msp430` | no |

### `Build`

How the program is built.

| Member | Type | Value |
|---|---|---|
| `Debug` | `bool` | `true` in a debug build |
| `Release` | `bool` | `true` when the build is not a debug one |
| `ArtifactCache` | `i32` | the seconds an artifact named after its content may be kept, see below |

### `Runtime`

Sizes of the target. Without the std the three are `i32`.

| Member | Type | Value |
|---|---|---|
| `PointerSize` | `Bytes` | the size of a pointer: 2, 4 or 8 bytes |
| `PointerBits` | `Bits` | the width of a pointer: 16, 32 or 64 bits |
| `CacheLineSize` | `Bytes` | the distance that keeps two values written by different threads off the same cache line: 256 on IBM z, 128 on 64-bit PowerPC and Apple AArch64, 32 on bare metal, 64 elsewhere |

### `Endian`

The [order of the bytes](https://en.wikipedia.org/wiki/Endianness) of a number. Each member is a `bool`.

| Member | `true` when |
|---|---|
| `Little` | the lowest byte comes first (x86, ARM, RISC-V, WebAssembly) |
| `Big` | the highest byte comes first (IBM z, SPARC, big-endian MIPS, PowerPC and ARM) |

### `ABI`

The [calling convention](https://en.wikipedia.org/wiki/X86_calling_conventions). Each member is a `bool`.

| Member | `true` when |
|---|---|
| `SysV` | x86-64 outside Windows: the System V convention |
| `Win64` | x86-64 on Windows |
| `Cdecl` | 32-bit x86 |
| `Stdcall` | 32-bit x86 on Windows |

### `Threads`

| Member | Type | `true` when |
|---|---|---|
| `supported` | `bool` | threads can be created: not on the web nor on bare metal |

### `CPU`

The instructions the program may use, chosen with [`--cpu` and `--features`](/docs/advanced/compiler-flags#target-cpu-and-features). Each member is a `bool`. Apart from `neon`, they are `false` outside x86-64.

| Member | Instructions | Note |
|---|---|---|
| `sse` | SSE | always on x86-64 |
| `sse2` | SSE2 | always on x86-64 |
| `sse3` | SSE3 |  |
| `ssse3` | SSSE3 |  |
| `sse4_1` | SSE4.1 |  |
| `sse4_2` | SSE4.2 |  |
| `avx` | AVX, 256-bit vectors |  |
| `avx2` | AVX2, 256-bit integer vectors |  |
| `avx512f` | AVX-512 Foundation, 512-bit vectors |  |
| `fma` | fused multiply-add |  |
| `bmi` | bit manipulation, set 1 |  |
| `bmi2` | bit manipulation, set 2 |  |
| `popcnt` | counting the bits set |  |
| `lzcnt` | counting the leading zeros |  |
| `aes` | AES encryption instructions |  |
| `sse_full` | SSE3, SSSE3, SSE4.1 and SSE4.2 together |  |
| `avx_full` | AVX, AVX2, FMA and AVX-512F together |  |
| `neon` | NEON vectors | always on AArch64 |

```djinn
if constexpr Platform.Unix && Arch.AnyArm { }
```

`Platform.Linux` is also true on Android, and `Platform.Web` on WASI. `djinnc` writes objects for x86, x86-64, AArch64
and wasm32; for the other architectures it can only emit IR (`--emit-ir`).

With the std, `Runtime.PointerSize` and `Runtime.CacheLineSize` are `Bytes` and `Runtime.PointerBits` is `Bits`;
`count()` gives the number. Without the std the three are `i32`.

`Build.ArtifactCache` is the seconds an artifact named after its content may be kept: `artifact-cache:` in the
`compiler:` section of `djinn.proj`, a year by default. A web server sends it with `Cache-Control: immutable`.
`Build.StaticCache` and `static-cache:` are its former names and still work.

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
