---
title: Time
---

## Overview

`std::sys` has three types for time:

- `Duration`, a span of time;
- `Instant`, a point on the monotonic clock, for measuring;
- `Clock`, the wall clock.

```djinn
import std::sys;

Instant start = Instant.now();
await Task.sleep(Duration.from_millis(20));
Duration taken = start.elapsed();
if (taken > Duration.from_seconds(1)) {
    Console.writeSync("slow: {0} ms\n", taken.as_millis());
}
```

## Duration

A span with microsecond precision, so a number of seconds is never read as milliseconds.

| Member | Description |
|---|---|
| `Duration.zero()`, `from_micros(i64)`, `from_millis(i64)`, `from_seconds(i64)` | `constexpr` |
| `as_micros()`, `as_millis()`, `as_seconds()` | truncated |
| `whole_millis()` | rounded up, so a wait never ends early |
| `==`, `<`, `<=`, `>`, `>=`, `+`, `-` | |

## Instant

A point on the monotonic clock. It never goes back and does not follow changes to the wall clock, so timeouts, rate
limits and measurements use it. Only the difference between two instants means something, so `Instant` is an opaque
type over the clock's microseconds (`struct Instant : opaque i64`): the raw count is read only with a cast, and since
opaque types keep only `==` and `!=`, ordering is `is_before`/`is_after`.

| Member | Description |
|---|---|
| `Instant.now()` | |
| `elapsed() → Duration` | the time since this instant |
| `since(Instant earlier) → Duration` | negative when `earlier` is later |
| `plus(Duration) → Instant` | |
| `is_before(Instant)`, `is_after(Instant)` | strict ordering |
| `==`, `!=` | |

## Clock

| Member | Description |
|---|---|
| `Clock.unix_millis() → i64` | milliseconds since 1970-01-01 00:00:00 UTC; it jumps when the system clock is set |

`Instant` and `Clock` work on the native and WebAssembly targets.
