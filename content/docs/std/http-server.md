---
title: HTTP server
---

## Overview

`HttpServer<H>` in `std::net` is an HTTP/1.1 server over [`Socket`](/docs/std/socket). A handler, any struct that implements
`HttpHandler`, answers each request; every connection runs on a task of its own, so a slow request does not hold back
the others. It is the base the planned `std::web` framework builds on (`djinnc/WEB_API.md` in the repository).

```djinn
import std::net;
import std::sys;
import std::types;

struct Hello : HttpHandler {
    async task<HttpServerResponse> handle(HttpServerRequest request) {
        if (request.path() != "/hello") {
            return HttpServerResponse.text(404, "not found");
        }
        string? name = request.query_value("name");
        if (name is Value who) {
            return HttpServerResponse.text(200, $"hello {who}");
        }
        return HttpServerResponse.text(200, "hello");
    }
}

unsafe async task<i32> serve() {
    Hello hello = {};
    mut HttpServer<Hello> server = HttpServer<Hello>(hello, HttpServerOptions { .port = 8080 });
    if (!server.start()) {
        return 1;
    }
    await server.run();
    return 0;
}
```

| Member | Description |
|---|---|
| `HttpServer<H>(H handler, HttpServerOptions options)` | `H` implements `HttpHandler` |
| `start() → bool` | binds and listens; false when the address or port cannot be used |
| `logger() → Logger` | the logger it writes rejected requests to (`std.net.http`) |
| `port() → i32` | the port it listens on (the one the system picked for port `0`) |
| `await run()` | accepts connections until `stop()`, then waits for the open ones to end |
| `await stop()` | stops accepting: requests in progress are answered, connections without one are closed, and `run()` returns. It does not wait itself, so a handler may call it |
| `await stop(Duration grace)` | the same, but what still runs after `grace` is cut off: its handler sees `Task.cancelled()` |
| `open_connections() → i32` | the connections being served |
| `handler` | the handler, shared by every connection |

`HttpServer` is native only: there is no server on the web targets.

## Options

`HttpServerOptions` has safe defaults: it listens on `127.0.0.1` only (set `address` to `"0.0.0.0"` to accept
connections from other machines), and every limit is on. Sizes are [`ByteSize`](/docs/std/built-in-types#bytesize)
and times [`Duration`](/docs/std/time); one left out (zero) takes its default when the server is made.

```djinn
HttpServerOptions options = {
    .port = 8080,
    .max_body_size = ByteSize.from_mib(8),
    .request_timeout = Duration.from_seconds(10),
};
```

| Field | Default | When it is exceeded |
|---|---|---|
| `address` | `"127.0.0.1"` | |
| `port` | `8080` | `0` lets the system pick a free port |
| `backlog` | `128` | |
| `max_header_size` | 32 KiB | `431` and the connection is closed |
| `max_headers` | 100 | `431` |
| `max_body_size` | 1 MiB | `413` |
| `request_timeout` | 30 s | time to receive one whole request once its first byte arrived; the connection is closed |
| `idle_timeout` | 120 s | time a kept-alive connection may wait for its next request |
| `send_timeout` | 30 s | time to send one response: a client that stops reading is cut off |
| `max_requests_per_connection` | 1000 | the last answer says `Connection: close` |
| `max_connections` | 1024 | the next ones wait in the `backlog`; `0` for no limit |

The time the handler takes is not limited. A request split over many packets is put together before it is parsed,
and the head is checked before any of the body is read: the body is framed only by what the checked head says.

## Rejected requests

A request the server refuses gets only a status line (`400`, `413`, `431`, `501`, `505`): the reason is never sent to
the client. It goes to the logger named `std.net.http` at `warn`, with the byte where the problem was found, so the
level is set at run time like any other logger's (see [Logger](/docs/std/logger)):

```text
rejected a request with 400: whitespace before a header's colon (byte 37)
```

`HttpServerRequest.parse` gives the same information as a value, `HttpRequestError` (`status`, `reason`, `offset`).

## Requests

`HttpServerRequest` owns its bytes; the views it gives live as long as it does.

| Member | Description |
|---|---|
| `method()` | `GET`, `POST`, ... |
| `target()` | the request target as sent, `/items?page=2` |
| `path()` | the target before `?`, still percent-encoded |
| `query()` | the target after `?`, empty when there is none |
| `query_string() → QueryString` | the query's parameters, see below |
| `query_value(str name) → string?` | the decoded value of the first parameter with this name |
| `header(str name)` | the value of the first header with this name, empty when there is none; letter case does not matter |
| `has_header(str name)` | |
| `header_count()`, `header_name(i32)`, `header_value(i32)` | every header, in order |
| `body()` | the body, already decoded when it was sent chunked |
| `minor()` | `0` for HTTP/1.0, `1` for HTTP/1.1 |
| `keep_alive()` | whether the client wants the connection kept open |
| `HttpServerRequest.parse(str head, str body, i32 max_headers) → result<HttpServerRequest, HttpRequestError>` | parses a head |

## Responses

```djinn
mut HttpServerResponse answer = HttpServerResponse.json(201, "{\"id\":7}");
answer.set_header("Location", "/items/7");
return answer;
```

| Member | Description |
|---|---|
| `HttpServerResponse(i32 status)` | an empty answer |
| `HttpServerResponse.text(i32 status, str body)` | `text/plain; charset=utf-8` |
| `HttpServerResponse.json(i32 status, str body)` | `application/json` |
| `set_header(str name, str value) → bool` | false, and nothing added, when the name is not a token, the value holds CR, LF or NUL (header injection), or the name is one the server writes itself |
| `set_body(str)`, `take_body(string)` | copies, or takes without copying |
| `close_after()` | closes the connection after this answer |
| `write_to(string_builder* out, bool head_only, bool keep_alive, i32 minor_version)` | the answer as bytes; the status line is always `HTTP/1.1` (RFC 9110 §6.2), and to an HTTP/1.0 client that keeps the connection it adds `Connection: keep-alive` |

The server writes `Date`, `Content-Length` and `Connection`. Answers to `HEAD` have the headers of the body without
it, and `1xx`, `204` and `304` answers have no body.

## What the server handles

- Persistent connections (HTTP/1.1 by default, HTTP/1.0 with `Connection: keep-alive`) and pipelined requests.
- Bodies with `Content-Length` or `Transfer-Encoding: chunked` (extensions and trailers are skipped). Any other transfer
  coding is `501`; both headers together, or two different lengths, are `400`.
- `Expect: 100-continue`: `100 Continue` is sent before the body is read.
- Malformed requests get `400` and the connection is closed: a missing or repeated `Host` in HTTP/1.1, whitespace
  before a header's colon, folded header lines, a bare LF, a NUL. Other versions than 1.0 and 1.1 get `505`.

There is no TLS: put the server behind a reverse proxy that terminates HTTPS.

## Status codes and URLs

`HttpStatus` lists the status codes of RFC 9110 (and `TooManyRequests`, 429); the value of each variant is its code.
`HttpStatuses` has the reason phrases and the classes.

```djinn
i32 code = HttpStatus::NotFound.getValue();      // 404
str reason = HttpStatuses.reason(code);          // "Not Found"
bool failed = HttpStatuses.is_client_error(code);
```

`Url` percent-encodes and decodes like JavaScript's functions of the same names (RFC 3986).

| Function | Description |
|---|---|
| `Url.encode_uri_component(str) → string` | every byte except `A-Z a-z 0-9 - . _ ~ ! * ' ( )` becomes `%XX` |
| `Url.encode_uri(str) → string` | also keeps the reserved characters `; , / ? : @ & = + $ #`, for a whole URL |
| `Url.decode_uri_component(str) → string?` | decodes every `%XX` |
| `Url.decode_uri(str) → string?` | keeps a `%XX` that stands for a reserved character, as `decodeURI` does |
| `Url.decode_form_component(str) → string?` | `application/x-www-form-urlencoded`: `+` is a space |

The decoders give `Empty` for a broken `%` sequence or a result that is not UTF-8.

`QueryString` reads the parameters of a query (`a=1&b=x%20y`) without copying it; names and values are decoded on
demand. An index out of range gives an empty or `Empty` result, never a read outside the text.

| Member | Description |
|---|---|
| `QueryString(str query)` | splits the query once; the text must outlive it |
| `count()`, `in_range(i32 index)` | |
| `raw_name_at(i32)`, `raw_value_at(i32)` | as written, still encoded |
| `name_at(i32) → string?`, `value_at(i32) → string?` | decoded |
| `index_of(str name)`, `has(str name)`, `get(str name) → string?` | the first parameter with this name; `-1` when there is none |
