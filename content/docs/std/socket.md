---
title: Socket
---

## Overview

The `Socket` struct in `std::net` provides async TCP socket operations built on top of the Djinn runtime's event loop
(IOCP on Windows, epoll on Linux). Sockets are IPv4.

```djinn
import std::net;
```

## Creating

| Call | Description |
|---|---|
| `Socket()` | A new TCP socket. Asserts on failure. |
| `Socket.open() → Socket?` | A new TCP socket, or `Empty` when the system refuses one. |

## Fields

| Field | Type | Description |
|---|---|---|
| `fd` | `i64` | File descriptor for the underlying socket |
| `connected` | `bool` | Whether the socket is currently connected |

## Methods

| Method | Description |
|---|---|
| `bind(i8* addr, i32 port) → i64` | Binds to an address and port; port `0` lets the system pick a free one. Negative on failure. |
| `listen(i32 backlog) → i64` | Starts listening for incoming connections. |
| `local_port() → i32` | The port the socket is bound to (the one picked for port `0`); `-1` when it is not bound. |
| `await accept() → Socket` | Accepts a connection. Asserts on failure. |
| `await try_accept() → Socket?` | Accepts a connection, or `Empty` when accepting failed (the listening socket was closed, or the system is out of sockets). |
| `await connect(i8* addr, i32 port) → i64` | Connects to a remote address. Negative on failure. |
| `await send(void* buf, i64 count) → i64` | Sends some of the bytes: the count sent, which can be less than `count`. |
| `await send_all(void* buf, i64 count) → i64` | Sends every byte, in as many sends as it takes. `count`, or `-1` when the connection failed first. |
| `await recv(void* buf, i64 count) → i64` | Receives up to `count` bytes; `0` when the peer closed. Sets `connected` to false then. |
| `shutdown() → i64` | Ends both directions: a `recv` waiting on this socket completes, so another task can stop a connection (a timeout). The socket still has to be closed. |
| `isConnected() → bool` | Whether the socket is connected. |
| `close() → i64` | Closes the socket. |

A call that fails immediately returns at once instead of waiting.

## Server Example

```djinn
import std::net;
import std::sys;

unsafe async task<void> echo(mut Socket client) {
    i8* buffer = (i8*)__djinn_alloc((size_long)1024);
    i64 n = await client.recv((void*)buffer, 1024);
    if (n > (i64)0) {
        await client.send_all((void*)buffer, n);
    }
    __djinn_free((void*)buffer);
    client.close();
}

unsafe async task<i32> serve() {
    mut Socket server = Socket();
    if (server.bind((i8*)"127.0.0.1", 8080) < (i64)0 || server.listen(128) < (i64)0) {
        return 1;
    }
    while (true) {
        Socket? next = await server.try_accept();
        if (next is Value client) {
            spawn echo(client);
        }
    }
    return 0;
}
```

`spawn` runs each connection on its own task. A task that is only stored in a variable does not run until it is
awaited.

For HTTP, use [`HttpServer`](/docs/std/http-server) instead of a raw socket.

## Client Example

```djinn
import std::net;

unsafe async task<i64> ask() {
    mut Socket socket = Socket();
    if (await socket.connect((i8*)"127.0.0.1", 8080) < (i64)0) {
        return -1;
    }
    str message = "Hello, server!";
    await socket.send_all((void*)message.data, (i64)message.length);
    i8* buffer = (i8*)__djinn_alloc((size_long)1024);
    i64 n = await socket.recv((void*)buffer, 1024);
    __djinn_free((void*)buffer);
    socket.close();
    return n;
}
```
