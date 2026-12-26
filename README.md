# Inkleaf

A small native Markdown reader for macOS (Apple silicon and Intel, macOS 13+), with light source editing.

## Download

1. Get `Inkleaf.zip` from the [latest release](https://github.com/chyashp/inkleaf/releases/latest).
2. Unzip it and move `Inkleaf.app` to Applications.
3. The app is not notarized by Apple, so macOS blocks the first launch. Open it once, then go to
   **System Settings → Privacy & Security** and click **Open Anyway**.

## Build and install

Needs only the Xcode Command Line Tools.

```sh
./build.sh           # build build/Inkleaf.app (ad-hoc signed)
./build.sh install   # build and copy to /Applications (or ~/Applications)
./build.sh clean
```

Quit Inkleaf before reinstalling.

## Use

Open a file with ⌘O, drag and drop, or **Open With** in Finder. Try [sample.md](sample.md).

| Keys | Action |
|---|---|
| ⌘E | Switch between reader and source editor |
| ⌘S | Save (nothing is written unless you save) |
| ⌘F, ⌘G, ⇧⌘G | Find, next, previous |
| ⌘+, ⌘-, ⌘0, pinch, ⌘-scroll, toolbar buttons | Zoom in, out, reset |

Theme (System, Light, Dark) and reader font are in the toolbar and the **View** menu, and are remembered.
The reader reloads when the file changes on disk; if you have unsaved edits it asks first.

## Make it the default for .md files

In Finder, select any `.md` file, press ⌘I, choose **Inkleaf** under **Open with**, then click **Change All…**.

## Safety

Documents are treated as untrusted:

- Raw HTML is shown as text, and page JavaScript is disabled.
- Remote images are not loaded. Only local images are read.
- Web and mail links open in your default apps. Local links open only other Markdown files.

## Third-party code

markdown-it 15.0.3 (MIT) with its dependencies, and highlight.js 11.13.0 (BSD-3-Clause), vendored from
the npm registry. Licences are in `Resources/vendor/` and inside the app bundle.
Fonts are the ones that ship with macOS.

## Licence

MIT, see [LICENSE](LICENSE).
