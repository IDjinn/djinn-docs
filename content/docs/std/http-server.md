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
| `port() → i32` | the port it listens on (the one the system picked for port `0`) |
| `await run()` | accepts connections until `stop()` |
| `await stop()` | stops accepting: `run()` returns; open connections finish their current request |
| `handler` | the handler, shared by every connection |

`HttpServer` is native only: there is no server on the web targets.

## Options

`HttpServerOptions` has safe defaults: it listens on `127.0.0.1` only (set `address` to `"0.0.0.0"` to accept
connections from other machines), and every limit is on.

| Field | Default | When it is exceeded |
|---|---|---|
| `address` | `"127.0.0.1"` | |
| `port` | `8080` | `0` lets the system pick a free port |
| `backlog` | `128` | |
| `max_header_bytes` | 32 KiB | `431` and the connection is closed |
| `max_headers` | 100 | `431` |
| `max_body_bytes` | 1 MiB | `413` |
| `request_timeout_ms` | 30 s | time to receive one whole request once its first byte arrived; the connection is closed |
| `idle_timeout_ms` | 120 s | time a kept-alive connection may wait for its next request |
| `max_requests_per_connection` | 1000 | the last answer says `Connection: close` |

The time the handler takes is not limited.

## Requests

`HttpServerRequest` owns its bytes; the views it gives live as long as it does.

| Member | Description |
|---|---|
| `method()` | `GET`, `POST`, ... |
| `target()` | the request target as sent, `/items?page=2` |
| `path()` | the target before `?`, still percent-encoded |
| `query()` | the target after `?`, empty when there is none |
| `query_value(str name) → string?` | the decoded value of a query parameter |
| `header(str name)` | the value of the first header with this name, empty when there is none; letter case does not matter |
| `has_header(str name)` | |
| `header_count()`, `header_name(i32)`, `header_value(i32)` | every header, in order |
| `body()` | the body, already decoded when it was sent chunked |
| `minor()` | `0` for HTTP/1.0, `1` for HTTP/1.1 |
| `keep_alive()` | whether the client wants the connection kept open |
| `HttpServerRequest.parse(str head, str body, i32 max_headers)` | parses a head; the error is the status to answer with |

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

`Url` percent-encodes and decodes (RFC 3986), and reads query strings.

| Function | Description |
|---|---|
| `Url.encode_component(str) → string` | every byte except `A-Z a-z 0-9 - . _ ~` becomes `%XX` |
| `Url.decode(str, bool plus_is_space) → string?` | `Empty` for a broken `%` sequence or a result that is not UTF-8 |
| `Url.query_value(str query, str name) → string?` | the decoded value of the first `name=value` pair |
