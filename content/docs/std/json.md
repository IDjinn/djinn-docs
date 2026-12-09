---
title: JSON
---

## Overview

`std::util` reads JSON into a `JsonDocument` (over the runtime's yyjson parser), streams it with `JsonReader`, and
writes it with `JsonWriter`. The `json!` macro turns a JSON literal into a document while compiling.

```djinn
import std::util;
```

## Writing

`JsonWriter` builds JSON text (RFC 8259) in a growing buffer. The caller opens and closes containers, names members
and writes values; commas, and line breaks when indented, are placed by the writer.

```djinn
mut JsonWriter json = JsonWriter();
json.begin_object();
json.key("name"); json.write_string("djinn");
json.key("tags"); json.begin_array(); json.write_i64(1); json.write_i64(2); json.end_array();
json.end_object();
str text = json.as_str();       // {"name":"djinn","tags":[1,2]}
```

| Member | Description |
|---|---|
| `JsonWriter()` | compact output |
| `JsonWriter.indented(i32 spaces)` | each nested value on a line of its own |
| `begin_object()`, `end_object()`, `begin_array()`, `end_array()` | containers |
| `key(str name)` | the name of the next member of the current object |
| `write_string(str)` | escapes `"`, `\` and control characters; UTF-8 is copied as it is |
| `write_i64`, `write_u64`, `write_bool`, `write_null` | |
| `write_f64(f64)` | the shortest text that reads back the same number; NaN and infinities are written as `null` |
| `write_raw(str json)` | JSON that is already serialized |
| `as_str()`, `into_string()`, `depth()` | the text, the text without copying, the open containers |

The writer does not check the structure: a key outside an object or a missing `end_*` gives invalid JSON.

Strings are scanned for the bytes to escape 16 bytes at a time on x86-64 (SSE2) and AArch64 (NEON), and 32 at a time
with AVX2 when the CPU has it (checked at run time). Elsewhere (WebAssembly, the JavaScript target, other CPUs) and for
the last bytes of a string, a plain byte loop does the same work: the output is identical on every target.

## Documents

`JsonDocument.parse` reads a whole text into a tree the document owns and frees when it goes out of scope. The
`JsonValue` views read from it are valid while it lives.

```djinn
JsonDocument doc = JsonDocument.parse(text);
if (!doc.ok()) {
    return;
}
str name = doc.root().get("user").get("name").as_str();
i64 age = doc.root().get("user").get("age").as_i64();
```

A missing member or index gives a value whose `exists()` is false, so lookups chain without checks in between; every
read of a missing or mismatched value gives the zero of its type.

| Member | Description |
|---|---|
| `JsonDocument.parse(str) → JsonDocument` | `ok()` is false when the text is not JSON |
| `ok()`, `root() → JsonValue` | |
| `exists()`, `kind()` | `kind` is `Json.NULL_KIND`, `BOOL`, `INT`, `REAL`, `STRING`, `ARRAY` or `OBJECT` |
| `is_null()`, `is_bool()`, `is_number()`, `is_string()`, `is_array()`, `is_object()` | |
| `get(str key)`, `has(str key)`, `at(i32 index)` | a member, an element |
| `length()` | elements, members, or bytes of a string |
| `key_at(i32)`, `value_at(i32)` | members in order; each call walks the object from the start |
| `as_i64()`, `as_f64()`, `as_bool()`, `as_str()` | `as_str` is a view into the document and may hold NUL bytes |

## The json! macro

`json!` checks a JSON literal while compiling and expands to the `JsonDocument` of it, so a malformed literal is a
compile error rather than a document that fails to parse at run time. It is a procedural macro, so it ships in a
library of its own next to the std: name it in `djinn.proj` (`libs: ['std_macros']`) or pass `--lib std_macros`.

```djinn
import std::util;
import std::macros;

JsonDocument config = json!{ "name": "api", "port": 8080, "tags": ["a", "b"], "debug": false };
JsonDocument list = json!([1, 2, 3]);
```

The braces of `json!{ ... }` are the object's own: its members go straight inside. Any other value is written whole:
`json!([ ... ])`, `json!("text")`, `json!(null)`. Checked: keys and strings in double quotes, numbers in JSON's form
(no hex, leading zeros, `_` or suffixes), `true`/`false`/`null`, no trailing comma, no duplicate key in an object,
nesting up to 512 levels. Values are constants; build JSON from variables with `JsonWriter`.

## Streaming

`JsonReader` reads a text one event at a time (`StartObject`, `Key`, `String`, `Number`, `EndObject`, ..., `End`) without building
a tree, for large inputs or when only a few values matter. Strings are unescaped and checked (UTF-8, surrogate pairs),
numbers are checked against JSON's grammar, nesting is limited (512 by default, `set_max_depth`), and an error stops
the reader with its line and column (`error`, `error_line`, `error_column`).

## Low-level handles

`Json` is the layer under `JsonDocument`: a document handle, and values as opaque `void*` handles into it, valid until
`Json.release`.

```djinn
void*? parsed = Json.parse(text, length);
if (parsed is Value document) {
    void* root = Json.root(document);
    void*? name = Json.get(root, "name");
    if (name is Value value && Json.kind(value) == Json.STRING) {
        i8* chars = Json.as_text(value);
    }
    Json.release(document);
}
```

| Function | Description |
|---|---|
| `parse(i8* text, i32 length) → void*?` | `Empty` when the text is not JSON |
| `root(document)`, `release(document)` | |
| `kind(value)` | `NULL_KIND`, `BOOL`, `INT`, `REAL`, `STRING`, `ARRAY`, `OBJECT` |
| `get(object, i8* key) → void*?` | a member by name |
| `at(array, i32 index) → void*?` | an element |
| `length(value)` | elements, members, or bytes of a string |
| `key_at(object, i32 index) → i8*?`, `value_at(object, i32 index) → void*?` | members in order; each call walks the object from the start |
| `as_int`, `as_real`, `as_bool`, `as_text` | the value |
