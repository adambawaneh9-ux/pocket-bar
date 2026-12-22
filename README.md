# MyPocketBar

<p align="center">
  <img src="site/assets/mypocketbar-icon.png" alt="MyPocketBar app icon" width="128" height="128">
</p>

MyPocketBar is a lightweight macOS menu bar utility. Version 2.1.0 adds native account sign-in, keeps three active tabs in a compact popover, and lets you swap any of them among 12 native tools — from clipboard history and a file shelf to a focus timer, calculator, color dropper, and keep-awake pulse.

**Live website:** [https://mypocketbar.github.io/mypocketbar/](https://mypocketbar.github.io/mypocketbar/)

**Downloads:** [GitHub Releases](https://github.com/mypocketbar/mypocketbar/releases)

## Features

Sign in from the popover with an **email verification code** or **Continue with Google**. Sessions stay in the macOS Keychain and refresh automatically. Settings shows the signed-in email and a Sign Out button. There is no payment or subscription wall — every tool stays available after sign-in.

The tab bar always shows **3 active tools**. Defaults are Clipboard, Morph, and Shelf. Open **Settings** from the gear in the footer to assign any of the 12 tools to Tab 1, Tab 2, or Tab 3. Picking a tool that already occupies another slot swaps the two slots. Your selection is saved in `UserDefaults` (`selectedToolSlots`) across launches, and **Reset to Defaults** restores Clipboard, Morph, and Shelf.

### Account Sign-In

- **Email verification code** — Enter your email, tap **Send Verification Code**, then enter the 6-digit code and **Verify & Sign In**. Resend the code or switch to a different email at any time.
- **Continue with Google** — Opens a native browser session and returns to MyPocketBar through `mypocketbar://auth-callback`. If Google is not enabled yet in the Supabase dashboard, the app asks you to use Email Code or enable Google under Authentication → Providers.
- **Stay signed in** — Access token, refresh token, and email are stored in Keychain. Expired access tokens refresh automatically.
- **Sign Out** — Settings shows your email at the top, with a Sign Out button that ends the Supabase session and clears Keychain.

### The 12 tools

- **Clipboard** — Search history, pin important clips, and click any row to copy it again.
- **Morph** — Clean tracking links, redact secrets, fix PDF line breaks, extract links and emails, pretty-print JSON, and trim plain text. Optional auto-clean for copied URLs.
- **Shelf** — Stash files, links, and snippets, then drag them back out. The menu bar icon shows a live item count.
- **Focus Pulse** — 15 / 25 / 45 minute sprints plus a custom duration, Start/Pause/Reset, a completion chime, and a **Park a Distraction** box for thoughts you want to review later.
- **Quick Calc** — Natural-language math, percentages, time math, and common unit conversions, with 1-click Copy and a short history.
- **Link Cleaner** — Grab or paste a URL, strip tracking parameters, see how many were removed, and copy the clean link.
- **Color Dropper** — Sample any pixel with the native macOS color sampler, copy HEX / RGB / HSL / SwiftUI values, keep a recent swatch history, and check WCAG contrast between the two latest colors.
- **Meeting Clock** — Compare Copenhagen, London, New York, San Francisco, Tokyo, and other cities with one time-offset slider, business-hours badges, and 1-click Copy of the meeting times.
- **Scratchpad** — Quick notes with word and character counts, bullet formatting, Copy All / Clear, and an optional auto-clear timer (Never, 1h, 24h).
- **Password Forge** — Offline pronounceable passphrases, strong passwords, and hex API tokens generated with `SecRandomCopyBytes`, plus a strength bar and 1-click Copy.
- **Text Diff** — Paste an original and a changed version to see a word-level diff with added/removed counts.
- **Awake & Pulse** — Keep the Mac awake for 15m, 30m, 1h, or indefinitely, and glance at battery, memory, and local IP.

## Install

1. Download [`MyPocketBar.dmg`](https://github.com/mypocketbar/mypocketbar/releases/latest/download/MyPocketBar.dmg) from the latest release.
2. Open `MyPocketBar.dmg` and drag `MyPocketBar.app` into Applications.
3. On first launch, right-click `MyPocketBar.app` and choose **Open**, or allow it in **System Settings → Privacy & Security**.

MyPocketBar lives in the menu bar. Click the sparkles icon to sign in, then open your three active tools. Use the gearshape button in the footer to customize those tabs or sign out.

## Build from source

Open `MyPocketBar/MyPocketBar.xcodeproj` in Xcode, or build from the command line:

```bash
xcodebuild -project MyPocketBar/MyPocketBar.xcodeproj -scheme MyPocketBar -configuration Release CODE_SIGNING_ALLOWED=NO ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO build
```

Requires macOS 13 or later. Version 2.1.0 is a universal `arm64` + `x86_64` build.
