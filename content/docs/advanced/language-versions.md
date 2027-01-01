---
title: Language Versions
---

A change that would break existing code applies only to sources that declare the language version that introduced it.
Code that declares nothing keeps behaving as before, so you move a project forward when you choose to.

## Declaring the version

Set it in the `compiler:` section of `djinn.proj`:

```yaml
compiler:
  language: "0.8"
```

On the command line, for loose files:

```bash
djinnc app.djinn --lang=0.8 -o app
```

The command line wins over `djinn.proj`. The version is `major.minor`, optionally with a patch. A source that declares
nothing, or something older, is in **0.7**. A version newer than your `djinnc` is an error.

## Single features

`language-features:` (or `--lang-feature=a,b`) turns a feature on by name without moving the version, so you can adopt
changes one at a time:

```yaml
compiler:
  language: "0.7"
  language-features: ['namespace-externs']
```

An unknown feature name is an error.

| Feature | On from | What changes |
| --- | --- | --- |
| `namespace-externs` | 0.8 | Reserved for the visibility of `extern` declarations without `public`; it changes nothing yet. |
| `lifetimes` | 0.15 | A borrow cannot outlive what it points at (`E5006`). See [Ownership](/docs/types/ownership). |
| `mutable-this` | 0.16 | What changes a value needs `mut`, and ends the borrows of its memory. |
| `delete-statement` | 0.16 | `delete p;` frees what `new` gave. |
| `exclusive-pointers` | 0.16 | Writing through a local pointer needs `mut T*` and ends the other pointers to the value. |
| `owned-new` | 0.16 | `new T()` gives an `owner<T>`. |

## Unknown project keys

From 0.8 on, `djinnc` warns about keys of `djinn.proj` it does not know, with the line they are on. What is nested under
`android:` is not checked. Older versions skip unknown keys in silence.

## Dependencies keep their own version

The setting belongs to the sources, not to the build:

| Sources | Version |
| --- | --- |
| Your project (including `sources:`) | its `djinn.proj`, or the options |
| The core library | the compiler's |
| `std` or web bindings compiled from source | their own `djinn.proj` |
| A `.djlib` | the one it was built in, shown by `djinnc --inspect-lib` |

So a project can raise its version before its libraries do, and the other way round. A `.djlib` that needs a newer
language than your `djinnc` has is refused.
