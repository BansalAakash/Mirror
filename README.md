# Mirror

A tiny macOS menu bar mirror. Click the icon to see yourself. Click anywhere else to make it go away.

- Mirrored (like a real mirror) camera view in a popover under the menu bar icon.
- Camera runs only while the mirror is open, so the green light goes off when it closes.
- Right-click the icon → **Quit Mirror**.
- Launches quietly into the menu bar (camera stays off until you click the mirror icon); reopening from Spotlight or Finder also opens the mirror.

## Install

Download `Mirror.dmg` from the [latest release](../../releases/latest), open it and drag **Mirror** into **Applications**. On first open, allow camera access.

The app is ad-hoc signed (not notarized), so the first time macOS may block it: right-click **Mirror.app → Open**, or allow it in **System Settings → Privacy & Security**.

To start it at login: **System Settings → General → Login Items → +** → Mirror.

## Build

Needs the Xcode command line tools (macOS 13+).

```bash
Scripts/build_app.sh
```

This produces a universal (Apple silicon + Intel) `Mirror.app`, with its icon drawn by `Scripts/make_icon.swift`, plus `Mirror.dmg`. The version comes from the latest git tag.
