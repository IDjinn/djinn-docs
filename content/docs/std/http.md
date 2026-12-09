---
title: HTTP
---

## Overview

`HttpClient` in `std::net` makes HTTP and HTTPS requests. A request is a task: it never blocks the calling thread.
Redirects are followed, and the system's TLS and certificates are used. To answer requests, see
[HTTP server](/docs/std/http-server); it also covers `HttpStatus` and `Url`.

```djinn
import std::net;
import std::sys;

task<void> show() {
    HttpResponse response = await HttpClient.get("https://example.com/");
    if (!response.ok()) {
        Console.writeSync("{0}\n", response.error());
        return;
    }
    Console.writeSync("{0}\n", response.text());
}
```

## Requests

`HttpClient.get(url)` asks with `GET`. `HttpClient.send(request)` sends an `HttpRequest`; each builder returns a changed
copy of the value, and allocates nothing.

```djinn
HttpRequest request = HttpRequest("https://example.com/items")
    .method("POST")
    .headers("Content-Type: application/json\nAccept: application/json")
    .body("{}")
    .timeout(5000)
    .limit(1048576);
HttpResponse response = await HttpClient.send(request);
```

| Builder | Default |
|---|---|
| `method(str)` | `GET` |
| `headers(str)` | none; `Name: value` lines separated by a newline |
| `body(str)` | empty |
| `timeout(i64 milliseconds)` | 30 seconds |
| `limit(i64 bytes)` | 16 MB, the longest answer accepted |

The texts of a request are views that only need to live until `send` is called.

## Responses

A request never throws: the `HttpResponse` says what happened. It owns its body and headers.

| Member | Description |
|---|---|
| `ok()` | an answer arrived with a status from 200 to 299 |
| `failed()` | no answer arrived |
| `status` | the HTTP status |
| `failure()` | `HttpFailure`: `None`, `BadRequest`, `Network`, `Timeout`, `Tls`, `TooLarge`, `Unsupported` |
| `error()` | what went wrong as a sentence, empty when `ok()` |
| `text()` | the body, valid while the response is |
| `header(str name)` | the value of a header, empty when there is none; letter case does not matter |
| `headers()` | all header lines |

Only `http` and `https` addresses are accepted.

## Platforms

| Target | Uses | Needs |
|---|---|---|
| Windows | WinHTTP | nothing |
| Android | `HttpURLConnection` | the `android.permission.INTERNET` permission |
| Linux, macOS | libcurl, loaded at run time | libcurl installed; without it a request fails with `Unsupported` |
| Web (`--target web` and `--target wasm`) | `fetch` | the browser's rules apply, CORS included; relative addresses resolve against the page |

In a user interface, `resource<T>` with `<Suspense>` and `<ErrorBoundary>` shows the wait and the errors
(see `libs/ui/README.md`).
