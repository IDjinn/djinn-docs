---
title: Task groups
description: TaskGroup runs tasks at the same time, waits for them, limits them and cancels them.
---

`spawn work();` starts a task and forgets it. A `TaskGroup` of `std::sys` keeps track of the tasks it starts:

```djinn
import std::sys;

async task<i32> load(i32 id) {
    await Task.delay(50);
    return id * 2;
}

task<i32> main() {
    mut TaskGroup group = TaskGroup();
    mut TaskHandle<i32> first = group.start_value(load(1));
    mut TaskHandle<i32> second = group.start_value(load(2));
    await group.wait_all();                     // 50 ms, not 100
    return (await first.value() ?? 0) + (await second.value() ?? 0);
}
```

| Member | Description |
|---|---|
| `start(task<void>)` | starts a task without a value |
| `start_value(task<T>) → TaskHandle<T>` | starts a task; `await handle.value()` gives its value, once |
| `start_result(task<result<T, E>>) → TaskHandle<result<T, E>>` | the task fails when the result is an `Error` |
| `start_throwing(task<T, E>) → TaskHandle<T>` | the task fails when it throws; the error is not kept |
| `await wait_all() → bool` | waits for every task; true when none failed |
| `await wait_all(Duration) → bool` | the same for a limited time: false when something still runs |
| `limit(i32)`, `await slot()` | how many may run, and the wait for a free place |
| `cancel()`, `cancelled()` | asks the tasks to stop |
| `running()`, `started()`, `failed()` | counters |

## Limits

`start` never waits. Await `slot()` before it:

```djinn
group.limit(8);
for (i32 id in 0..1000) {
    await group.slot();
    group.start_value(load(id));
}
await group.wait_all();
```

## Cancelling

Cancelling is cooperative: nothing stops a task from outside. In a task of a cancelled group

- `Task.cancelled()` is true;
- `Task.delay` and `Task.sleep` return at once, also the ones that were waiting;
- `connect`, `try_accept`, `send` and `recv` of a `Socket` end with their failure value, also the ones that were waiting.

The task goes on from there and returns by itself, so a loop has to ask:

```djinn
async task<void> poll() {
    while (!Task.cancelled()) {
        await Task.delay(1000);
    }
}
```

Files and work on another thread run to their end. What a task awaits or spawns is cancelled with it, and so is a group it
makes.

## Failures

The first task that fails cancels the others, and `wait_all` gives `false`. Return a `result` when you need the error:
`start_result` keeps it in the handle.

## Leaving the scope

Call `wait_all` before the function that made the group returns. A group that goes away while tasks run cancels them but
cannot wait for them, so they must not use local variables of that function.

Task groups are native only: they are not available on the web target.
