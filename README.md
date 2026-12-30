# Djinn Documentation Site

The documentation site for [Djinn](https://github.com/IDjinn/djinn), a C-like compiled language on LLVM.

The site is a Djinn program built with Djinn's own UI framework (`libs/ui`). Compiled natively, it is a static site
generator: it reads the Markdown in `content/docs` and writes every page as HTML. The interactive parts (search, theme
switch, the mobile menu, live examples and the code editor) are `[Client]` islands compiled to JavaScript with
`--target web`.

## Requirements

`djinnc` 0.9 or newer, with the `ui` and `ui_macros` libraries (`install.sh --ui`), a POSIX shell (Git Bash on
Windows) and `git`, which fetches the standard library for the API reference.

## Build and preview

```bash
site/build.sh                  # writes the static site to out/
site/build.sh --serve          # builds, then serves out/ on http://localhost:3000 (PORT overrides it)
site/build.sh --release        # an optimized build (does not link with djinnc 0.9.0)
```

`out/` holds one `index.html` per page, `404.html`, the island scripts (`app.js`, `djinn.<hash>.js`), the raw Markdown
of each page (`/docs/<page>.md`), `llms.txt` and `llms-full.txt`. Any static host can serve it.

## API reference

The pages under `/docs/api` are generated from the XML documentation comments (`///`) of the standard library, one page
per namespace. Nothing about them is committed here: `site/build.sh` fetches `std/` from the compiler's repository
(`master`, or `DJINN_STD_REF`), and `DJINN_STD=<path to a std folder>` builds from a local checkout instead.

Every documented type, function and member that is not `private` is listed. The tags used are `summary`, `typeparam`,
`param`, `returns`, `value`, `exception`, `remarks`, `example` and `seealso`, with `c`, `code`, `see`, `paramref`,
`typeparamref`, `para` and `list` inside them.

## Deploy

`.github/workflows/deploy.yml` builds the site on a Windows runner (Vercel's build image has no djinnc, and
the Windows release is the one that ships the ui libraries) and uploads `out/` to Vercel already built: production on `main`, a preview for each pull request. It needs the
repository secrets `VERCEL_TOKEN`, `VERCEL_ORG_ID` and `VERCEL_PROJECT_ID`. `vercel.json` turns off Vercel's own Git
builds.

## Layout

| Path                    | Description                                                                 |
| ----------------------- | --------------------------------------------------------------------------- |
| `content/docs`          | The pages, as Markdown. `meta.json` in each folder orders the sidebar.      |
| `site/djinn.proj`       | The project: `std`, `ui_macros` and `ui`.                                    |
| `site/styles.css`       | The theme: Fumadocs' neutral palette, light and dark.                       |
| `site/src/app.*`        | The application: picks the page for a path.                                 |
| `site/src/layout.*`     | Sidebar, navbar, table of contents, page actions, code blocks and examples. |
| `site/src/markdown.*`   | Markdown to UI nodes, with the components below.                            |
| `site/src/content.*`    | Reads `content/docs`, builds the tree, the search index and `llms.txt`.     |
| `site/src/api.native.djinn` | The API reference, from the documentation comments of `std`.            |
| `site/src/highlight.djinn` | Syntax highlighting (Djinn, shell, YAML), shared by the page and the editor. |
| `site/src/islands.djinn`   | The `[Client]` islands.                                                  |
| `site/src/examples/`    | Live examples, mounted with `<Example name="..."/>`.                         |

Files named `*.native.djinn` are only in the generator, `*.web.djinn` only in the browser build.

## Writing pages

Each page is Markdown (GFM tables, fenced code) with front matter:

```markdown
---
title: Functions
description: Declaring and calling functions.
---
```

Code fences take a language (`djinn`, `bash`, `yaml`, ...) and optional meta:

- ```` ```djinn title="main.djinn" ```` shows a title above the block.
- ```` ```djinn editor ```` makes the block an editable example with live highlighting.

Components:

```markdown
<Callout type="info|warn|error" title="Optional">Text</Callout>

<Cards>
  <Card title="Installation" href="/docs/installation">Install the compiler.</Card>
</Cards>

<Example name="counter" title="A counter" />
```

`<Example>` renders a live UI component next to its source: add a `[Client]` island in `site/src/examples/<name>.djinn`
and map the name in `Examples.mount` (`site/src/layout.native.djinn`).

Links between pages may point at the `.md` file (`./functions.md`); they are rewritten to the page URL.
