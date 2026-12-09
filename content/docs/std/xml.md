---
title: XML
---

## Overview

`std::format` writes XML 1.0 with `xml_writer` and reads it with `xml_reader`, a pull reader. Both are written in
Djinn, next to `csv_reader` and `toml_reader`.

```djinn
import std::format;
```

## Writing

```djinn
xml_writer out = xml_writer();
out.declaration();
out.start_element("user");
out.attribute("id", "7");
out.text("Ana & Bia");
out.end_element();
str text = out.as_str();   // <?xml version="1.0" encoding="UTF-8"?><user id="7">Ana &amp; Bia</user>
```

| Member | Description |
|---|---|
| `declaration() → bool` | the XML declaration; only before anything else |
| `start_element(str name) → bool` | false for a name XML does not accept |
| `attribute(str name, str value) → bool` | only right after `start_element` |
| `text(str)` | escapes `&`, `<`, `>` (and CR) |
| `cdata(str) → bool` | the text is sanitized like `text`, and a `]]>` inside is split over two sections, so it cannot close the section early |
| `comment(str) → bool` | false for `--` or a trailing `-` |
| `end_element() → bool` | `<a/>` when the element is empty |
| `depth()`, `is_complete()`, `as_str()`, `to_string()` | |

Attribute values also escape `"`, `'`, LF and TAB. Bytes XML cannot carry (control characters, invalid UTF-8, U+FFFE,
U+FFFF) are written as U+FFFD.

## Reading

```djinn
xml_reader reader = xml_reader("<a id=\"1\">hi &amp; bye</a>");
while (true) {
    XmlEvent event = reader.next();
    if (event == XmlEvent::End || event == XmlEvent::Error) {
        break;
    }
    if (event == XmlEvent::StartElement) {
        optional<str> id = reader.attribute("id");
    }
    if (event == XmlEvent::Text) {
        str text = reader.text();   // "hi & bye"
    }
}
```

| Member | Description |
|---|---|
| `next() → XmlEvent` | `StartElement`, `EndElement`, `Text`, `End` or `Error`; a self-closing tag gives a start and an end |
| `name()` | the element name of a start or end |
| `text()` | decoded text: the five predefined entities, `&#NN;` and `&#xHH;`, CDATA; CR and CRLF become LF |
| `attribute(str name) → optional<str>`, `attribute_count()`, `attribute_name_at(size)`, `attribute_value_at(size)` | attributes of the current start |
| `depth()` | the open elements |
| `set_skip_whitespace(bool)` | whitespace-only text is skipped by default |
| `error()`, `error_line()`, `error_column()` | why and where it stopped (column in bytes) |

The texts returned are valid until the next call to `next`. After an `Error`, `next` keeps returning `Error`.

Mismatched or stray end tags, a second root, text outside the root, duplicate attributes, unknown entities and invalid
UTF-8 are errors.

## Security

Document type declarations are skipped, never read: no DTD is loaded, no external entity is resolved and no entity is
expanded except the predefined ones and character references. A document cannot read files, reach the network or
expand into a huge text ("billion laughs").

Namespaces get no special handling: `a:b` is a plain name.

Text, attribute values and comments are scanned 16 or 32 bytes at a time with SIMD (SSE2/AVX2 on x86-64, NEON on
AArch64) to find the next byte that needs work; other targets use a byte loop with the same result.
