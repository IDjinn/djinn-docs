---
title: Logger
---

## Overview

The `Logger` struct in `std::logger` writes leveled, printf-style messages through the runtime's logger. Loggers are found by name, and writes are asynchronous by default.

```djinn
import std::logger;
```

## Log Levels

The levels are the `LoggerLevel` enum, in this order:

| Level | Value | Description |
|---|---|---|
| `TRACE` | 0 | Fine-grained diagnostic information |
| `DEBUG` | 1 | Debugging information |
| `INFO` | 2 | Informational messages |
| `WARN` | 3 | Potentially harmful situations |
| `ERROR` | 4 | Error events |
| `FATAL` | 5 | Critical errors that may cause termination |

## Constructors

```djinn
Logger log = Logger("my-service");
Logger ui = Logger("ui.native", "UI");
```

`Logger(name)` gets the runtime logger with that name. `Logger(name, prefix)` also stores a prefix. The output pattern is not changed from code.

`Logger.shared()` returns the runtime's shared logger.

## Methods

| Method | Description |
|---|---|
| `trace(str message)` | Log at TRACE level |
| `debug(str message)` | Log at DEBUG level |
| `info(str message)` | Log at INFO level |
| `warn(str message)` | Log at WARN level |
| `error(str message)` | Log at ERROR level |
| `fatal(str message)` | Log at FATAL level |
| `enabled(i32 level)` | `true` when a message at that level is written |
| `setLevel(i32 level)` | Change the minimum log level |
| `setAsync(bool enabled)` | Write on a background thread (on by default) or inline |
| `Logger.flush()` | Write all pending messages from every logger |
| `Logger.compiled(i32 level)` | `true` when the level is not removed at compile time |

There is no `destroy()` method. The logger is not freed by a call.

## Macros

`logger!` takes a level (`trace`, `debug`, `info`, `warn`, `error` or `fatal`), an optional logger instance, a printf
format and its arguments. Without an instance it writes to the shared logger. `logger_if!` takes a condition first and
checks it after the level. Both are lazy: when the level is compiled out or the logger's level is higher, the
arguments are not evaluated.

```djinn
logger!(info, "started on port %d", 8080);
logger!(warn, log, "retrying (%d of %d)", attempt, max_attempts);
logger_if!(failures > 3, error, log, "too many failures: %d", failures);
```

## Example

```djinn
import std::logger;

void main() {
    Logger log = Logger("app");

    log.info("Application started");
    log.debug("Loading configuration...");
    log.warn("Config file not found, using defaults");
    log.error("Failed to connect to database");

    Logger.flush();
}
```
