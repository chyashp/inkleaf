---
title: Inkleaf sample
---

# Inkleaf sample

A quick tour of what the reader renders. Jump to [code](#code) or [security](#security-checks).

## Text

**Bold**, *italic*, ~~struck out~~, `inline code`, and an autolink: https://commonmark.org.
An [external link](https://example.com) opens in your browser. A [relative Markdown link](README.md) opens in Inkleaf.

> Reading mode is the default. Press **⌘E** to edit the source, **⌘S** to save.

## Lists

- [x] GFM task list, done
- [ ] Not done yet
- Ordinary bullet
  1. Nested and numbered
  2. Second

## Table

| Shortcut | Action          | Where  |
|:---------|:---------------:|-------:|
| ⌘E       | Edit / read     | Window |
| ⌘F       | Find            | Window |
| ⌘+ / ⌘-  | Zoom in / out   | View   |

## Code

```swift
struct Leaf {
    let name: String
    var pages = 42   // comment
    func describe() -> String { "\(name): \(pages)" }
}
```

```python
def greet(name: str = "world") -> None:
    print(f"hello, {name}")
```

```
A block with no language: <b>not bold</b>
```

## Images

Relative local image:

![A leaf](sample-images/leaf.svg)

Remote images are not loaded:

![Remote example](https://example.com/image.png)

---

## Security checks

None of the following may run or render as HTML:

<script>document.body.innerHTML = "script ran";</script>

<img src="x" onerror="alert(1)">

[javascript link](javascript:alert(1))
