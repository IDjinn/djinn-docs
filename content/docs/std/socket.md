---
title: Socket
---

## Overview

The `Socket` struct in `std::net` provides async TCP socket operations built on top of the Djinn runtime's event loop.

```djinn
import std::net;
```

## Constructor

```djinn
Socket sock = Socket();
```

Creates a new TCP socket. Asserts on failure.

## Fields

| Field | Type | Description |
|---|---|---|
| `fd` | `i64` | File descriptor for the underlying socket |
| `connected` | `bool` | Whether the socket is currently connected |

## Methods

| Method | Description |
|---|---|
| `bind(i8* addr, i32 port) → i64` | Binds the socket to an address and port. |
| `listen(i32 backlog) → i64` | Starts listening for incoming connections. |
| `await accept() → Socket` | Async. Accepts an incoming connection, returns a new Socket. |
| `await connect(i8* addr, i32 port) → i64` | Async. Connects to a remote address. |
| `await send(void* buf, i64 count) → i64` | Async. Sends data. Asserts if not connected. |
| `await recv(void* buf, i64 count) → i64` | Async. Receives data. Sets connected=false on disconnect. |
| `isConnected() → bool` | Returns whether the socket is connected. |
| `close() → i64` | Closes the socket. |

## Server Example

```djinn
import std::net;
import std::sys;

task<void> main() {
    Socket server = Socket();
    server.bind("0.0.0.0", 8080);
    server.listen(128);

    while (true) {
        Socket client = await server.accept();
        i8* buf = i8[1024];
        i64 n = await client.recv(buf, 1024);
        await client.send(buf, n);  // echo back
        client.close();
    }
}
```

## Client Example

```djinn
import std::net;

task<void> main() {
    Socket sock = Socket();
    await sock.connect("127.0.0.1", 8080);

    i8* msg = "Hello, server!";
    await sock.send(msg, 14);

    i8* buf = i8[1024];
    i64 n = await sock.recv(buf, 1024);

    sock.close();
}
```
