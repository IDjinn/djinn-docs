---
title: JSON
---

## Overview

`std::util` reads JSON with `Json` (a document over the runtime's yyjson parser) and writes it with `JsonWriter`.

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

## Reading

`Json.parse` returns a document handle; values are opaque `void*` handles into it, valid until `Json.release`.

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
