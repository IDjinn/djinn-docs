---
title: Documentation Comments
---

A comment that starts with `///` (or a `/** */` block) above a declaration documents it. The [language server](../tooling/language-server) shows it in hover, completion and signature help.

Written with the [XML tags of C#](https://learn.microsoft.com/dotnet/csharp/language-reference/xmldoc/recommended-tags), it is rendered in sections:

```djinn
/// <summary>Scales a square by <paramref name="factor"/>.</summary>
/// <param name="shape">The square, see <see cref="Square.area"/>.</param>
/// <param name="factor">How many times.</param>
/// <returns>The new area, always &lt; 100.</returns>
i32 scale(Square shape, i32 factor) {
    return shape.area() * factor;
}
```

A comment without tags is shown as it is written. A comment at the end of a line of code documents nothing.

The compiler treats documentation comments as ordinary comments: it does not check them and writes no documentation file. The checks below come from the language server.

## Tags

| Tag | Meaning |
| --- | --- |
| `<summary>` | What the declaration is for. |
| `<remarks>` | Anything longer than the summary. |
| `<param name="x">` | A parameter, or a field in the header of a record struct. |
| `<typeparam name="T">` | A type parameter. |
| `<returns>` | The result of a function. |
| `<value>` | What a property stands for. |
| `<exception cref="E">` | An error the function can report, and when. |
| `<example>` | How to use it, usually with `<code>`. |
| `<seealso cref="X"/>` | A related declaration, listed at the end. |
| `<inheritdoc/>` | Takes the documentation of the interface member, or of `cref`. |

Inside a text:

| Tag | Meaning |
| --- | --- |
| `<see cref="X"/>` | A link to a declaration. `href` links to a page, `langword` names a keyword. |
| `<paramref name="x"/>`, `<typeparamref name="T"/>` | A parameter or type parameter by name. |
| `<c>`, `<code>` | Inline code and a code block (`language` defaults to `djinn`). |
| `<para>`, `<br/>` | A new paragraph, a line break. |
| `<list type="bullet">` | A list: `bullet`, `number` or `table`, with `<listheader>`, `<item>`, `<term>` and `<description>`. |
| `<b>`, `<i>`, `<a href="...">` | Bold, italic, a link. |

## Writing the XML

Outside code, write `&lt;` for `<` and `&amp;` for `&`. Inside `<c>` and `<code>` the text is taken as it is, so generics need no escaping:

```djinn
/// Splits the line, for example <c>List<str> parts = split(line);</c>
```

## References

`cref` accepts a name, `Type.member`, `namespace::Name` and generic names written `List{T}` or `List<T>`. A member of an interface that has an implementation without a comment passes its documentation on to it:

```djinn
interface Shape {
    /// <summary>The area.</summary>
    i32 area();
}

struct Square {
    i32 side;
}

impl Shape for Square {
    // hover shows "The area."
    i32 area() {
        return this.side * this.side;
    }
}
```

## In the editor

- Typing `///` above a declaration writes a comment with a tag for each type parameter, parameter and result. The code action **Add documentation comment** does the same.
- Completion offers tags after `<`, closing tags after `</`, attributes, parameter names and `cref` targets.
- Go to definition, find references and rename work through `name` and `cref`.
- Findings, most with a quick fix:

| Id | Finding |
| --- | --- |
| `doc-xml` | Malformed XML. |
| `doc-unknown-tag` | A tag that is not in the tables above. |
| `doc-param`, `doc-typeparam` | A name the declaration does not have, or described twice. |
| `doc-missing-param` | Some parameters are described and others are not. |
| `doc-cref` | A `cref` that names nothing. |

Turn one off in `djinn.editor` with `lint-disable: doc-missing-param`.
