# Mirror — notes for agents

- Single-file AppKit app: `Sources/Mirror/main.swift`. `NSStatusItem` (custom template vanity-mirror icon, defaulting near the right side via `NSStatusItem Preferred Position Item-0` so it isn't hidden behind a MacBook notch) + `NSPopover` (`.applicationDefined` with outside-click/Escape/resign-active dismiss monitors) holding an `AVCaptureVideoPreviewLayer`, mirrored by hand (`automaticallyAdjustsVideoMirroring = false`).
- Launches quietly into the menu bar without auto-opening the popover; camera session starts in `showMirror()` (guarded on `popover.isShown`) and stops in `popoverDidClose` so the camera light never stays on.
- Prefers the built-in camera over Continuity Camera.
- `Scripts/build_app.sh`: per-arch `swift build --triple` + `lipo` (multi-arch `--arch` needs full Xcode, not available here), icon via `Scripts/make_icon.swift` + `iconutil`, ad-hoc codesign, DMG with an Applications link. Version = latest git tag.
- Bundle id `com.aakash.mirror`, `LSUIElement`, `NSCameraUsageDescription` set in the generated Info.plist.
- Release: tag `vX.Y.Z`, rebuild, install to `/Applications`, attach `Mirror.dmg` to the GitHub release. Version numbers never pass .9 (1.0.9 → 1.1.0).
