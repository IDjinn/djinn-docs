---
title: UI Framework
description: One component code base for native windows, Android and the web.
---

`libs/ui` is an optional library: components with fine-grained reactivity (`render` runs once, there is no virtual DOM), JSX-like markup through the `html!` macro, and render modes declared in code. The desktop host draws with Vulkan or a software rasterizer, Android has its own host, and `--target web` compiles the same components to JavaScript. A program that does not list the library pays nothing for it.

This site is built with it: the pages are HTML written by a Djinn program, and the search, the theme switch and the examples below are islands compiled to JavaScript.

```yaml
compiler:
  libs: ['std', 'ui_macros', 'ui']
```

`ui_macros` holds `html!`, `css!`, `[Application]`, `[Server]`, `[Client]` and `[Static]`. Both libraries live in `namespace ui`, so `import ui;` brings everything. Install them with `install.sh --ui`.

## Components and signals

A component is a struct with a `Node render()` method. Its fields are its props. `render` runs once: a `signal<T>` read inside `{...}` updates only the text, attribute or branch that read it.

<Example name="counter" title="A counter" />

- `state<T>(value)` makes a `signal<T>`. `get()` reads it and tracks the read, `peek()` reads without tracking, `set()` writes and wakes only what read it.
- `derived<T>(fn)` makes a `memo<T>`, recomputed when what it read changes.
- `effect(fn)`, `Reactive.batch(fn)` and `Reactive.untrack(fn)` work as in SolidJS.
- `T` is a trivial type: numbers, `bool`, `str`, slices and plain structs.

## Markup

| Written | Becomes |
|---|---|
| `<div class="a">` | `Node.element("div").attr("class", "a")` |
| `class={expr}` | one effect that sets that attribute |
| `on_click={f}` | a listener, never an attribute |
| `{expr}` | one text node updated in place; a `Node` value becomes a region |
| `<Button label="x">children</Button>` | the component mounted with those props, `children` in its `Node children` field |
| `{if (c) { ... } else { ... }}` | only the active branch is mounted |
| `{for (T x in xs) key(x.id) { ... }}` | a keyed list (fewest moves) |
| `{for (T x in xs) { ... }}` | a list matched by value |
| `bind:value={signal}` | a field bound both ways |

Lowercase tags are elements and capitalized tags are components.

<Example name="todos" title="A list and a bound field" />

## The kit

The kit holds ready-made components styled by the default theme, the same on every platform: `Button`, `Switch`, `Checkbox`, `Tab` and `TabPanel`, `Select`, `Menu`, `Tooltip`, `Dialog`, `Field`, `Table`, the shadcn set (`Card`, `Badge`, `Alert`, `Progress`, `Slider`, `Sheet`, ...) and the navigation components (`Stack`, `Drawer`, `TabBar`, `Stepper`).

<Example name="kit" title="Kit components" />

The theme is a set of `--ui-*` custom properties in cascade layers, so any rule of the app wins. `Theme.set(ThemeMode.DARK)` and `Theme.toggle()` switch the scheme and keep the choice.

## Styles

`css!{...}` is a stylesheet written as CSS and checked while compiling: an unknown property is an error at that spot. It expands to a `str`.

```djinn
struct Card {
    str title;

    public unsafe Node render() {
        Styles.once(css!{
            .card { padding: 8px 1.5rem; border-radius: 8px; &:hover { background-color: #f1f5f9; } }
        });
        return html!{ <section class="card">{this.title}</section> };
    }
}
```

`Styles.add(text)` takes any stylesheet (a file, the output of Tailwind) and `Styles.without_theme()` drops the default theme.

## Render modes

The render mode is declared in code. The most specific declaration wins.

| Where | Declaration |
|---|---|
| app | `[Application(render: client \| hydrate \| server \| static)]` |
| component | `[Server]`, `[Client]`, `[Static]` |

- `server` is the default of `[Application]`. The page is rendered once, no listener is kept, and no code reaches the browser except the `[Client]` islands.
- `static` is `server` done once: the program writes a whole site with `--out <dir>`.
- `[Client]` makes a struct an island: the server writes its HTML and its props (`data-props`), and the browser takes it over. `[Client(load: visible | load | idle | interaction)]` says when.
- `hydrate` and `client` pages need the WebAssembly add-on (`--target wasm`).

An `on_click` in a page rendered on the server does nothing in the browser: put the interactive part in a `[Client]` island.

```djinn editor
import ui;

[Application(render: static)]
struct Site {
    public unsafe Node render() {
        return html!{
            <main class="page stack">
                <h1>Hello</h1>
                <Counter start={5}/>
            </main>
        };
    }
}

// An island: its fields are its props, written into the page by the server.
[Client(load: idle)]
struct Counter {
    i32 start;

    public unsafe Node render() {
        signal<i32> count = persisted<i32>("counter", this.start);
        return html!{ <button on_click={() => count.set(count.get() + 1)}>{count}</button> };
    }
}
```

The same program is built twice: natively it is the server (or the static site generator), with `--target web` it is the JavaScript of its islands.

```bash
djinnc . -o build/server                     # the server
djinnc . -o build/public/app --target web    # app.js and djinn.<hash>.js
build/server --out out --public build/public # a static site in out/
build/server --serve 8080 --public build/public
```

An island prop is a `bool`, `i32`, `u32`, `str` or a slice of those.

## Async and data

Event handlers, timers and hotkeys may call async functions; the page keeps running while the task waits.

```djinn
struct Profile {
    public Node render() {
        resource<str> name = resource<str>.checked("", () => Fetch.text("https://example.com/name"));
        return html!{ <h2>{name.get()}</h2> };
    }
}

<ErrorBoundary><Suspense><Profile/></Suspense></ErrorBoundary>
```

- `resource<T>(initial, fetch)` holds a value an async function fetches. `<Suspense>` shows a skeleton while it waits, `<ErrorBoundary>` shows the error and a retry.
- `Background.compute<T>(fn)` runs CPU work on a worker thread natively.
- [`std::net::HttpClient`](/docs/std/http) works on every target.

## Storage and routing

```djinn
signal<i32> count = persisted<i32>("counter/value", 0);   // read back at start, saved on every change
Storage.set_text("draft", text);
```

`Storage` keeps text under keys: a file natively, `localStorage` on the web. `Router` keeps the history (`navigate`, `back`, `path()`), matches `:name` segments, and `Outlet` shows the page of the current path with a transition. `Link` navigates without leaving the app.

## More

- **Media**: `<img>` (PNG, JPEG, WebP, `object-fit`, `zoomable`), `<video>`, and a `Media` API for the device's pictures.
- **Input**: focus and Tab order, `Hotkeys.on("Mod+K", scope, handler)`, scrolling with momentum, pinch to zoom.
- **Lists**: `VirtualList` and `VirtualRows` mount only the rows in view.

The full reference is [libs/ui/README.md](https://github.com/IDjinn/djinn/blob/master/libs/ui/README.md). The [examples](https://github.com/IDjinn/djinn/tree/master/examples) build a native window (`ui-native`), a web site (`ui-web`) and Android apps.
