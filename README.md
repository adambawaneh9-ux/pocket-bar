# MyPocketBar

<p align="center">
  <img src="site/assets/mypocketbar-icon.png" alt="MyPocketBar app icon" width="128" height="128">
</p>

MyPocketBar is a lightweight macOS menu bar utility. It keeps a searchable clipboard history, morphs copied text in place, and stashes files, links, and snippets on a temporary shelf — all from a compact popover.

**Live website:** [https://adambawaneh9-ux.github.io/pocket-bar/](https://adambawaneh9-ux.github.io/pocket-bar/)

**Downloads:** [GitHub Releases](https://github.com/adambawaneh9-ux/pocket-bar/releases)

## Features

- **Clipboard** — Search history, pin important clips, and click any row to copy it again.
- **Morph** — Clean tracking links, redact secrets, fix PDF line breaks, extract links and emails, pretty-print JSON, and trim plain text. Optional auto-clean for copied URLs.
- **Shelf** — Stash files, links, and text, then drag them back out. The menu bar icon shows a live item count.

## Install

1. Download [`MyPocketBar-macOS.zip`](https://github.com/adambawaneh9-ux/pocket-bar/releases/latest/download/MyPocketBar-macOS.zip) from the latest release.
2. Unzip it and drag `MyPocketBar.app` into Applications.
3. The first time you open this unsigned Mac app, right-click `MyPocketBar.app` and choose **Open**, or allow it once in **System Settings → Privacy & Security**.

MyPocketBar lives in the menu bar. Click the sparkles icon to open Clipboard, Morph, and Shelf.

## Build from source

Open `MyPocketBar/MyPocketBar.xcodeproj` in Xcode, or build from the command line:

```bash
xcodebuild -project MyPocketBar/MyPocketBar.xcodeproj -scheme MyPocketBar -configuration Release CODE_SIGNING_ALLOWED=NO build
```

Requires macOS 13 or later.
