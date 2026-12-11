# Single-file macOS apps

A native SwiftUI app in one Swift file. You don't need an Xcode project or any dependencies, just the Command Line Tools (`xcode-select --install`).

It works well with coding agents like Claude Code, because one file is easy to read and change. It's also a quick way to put a native window around a shell script.

## How it works

1. **Write one Swift file with `@main`.** Put it on your `App` struct, with your SwiftUI views below it in the same file.
2. **Compile it.** `-parse-as-library` is what lets `@main` work in a single file:
   ```sh
   xcrun swiftc -O -parse-as-library -target arm64-apple-macos14.0 App.swift -o MyApp
   ```
3. **Make a bundle.** A `.app` is just a folder. Put the binary in `MyApp.app/Contents/MacOS/MyApp`.
4. **Add `MyApp.app/Contents/Info.plist`.** These are the keys you need:
   ```xml
   <key>CFBundleExecutable</key><string>MyApp</string>
   <key>CFBundleIdentifier</key><string>com.example.MyApp</string>
   <key>CFBundlePackageType</key><string>APPL</string>
   <key>NSPrincipalClass</key><string>NSApplication</string>
   ```
5. **Sign it ad hoc** so macOS will run it on this Mac: `codesign --force --sign - MyApp.app`

That's it. [`build.sh`](build.sh) does all five steps. Set `APP` and `BUNDLE_ID` at the top, then run it.

Your editor may warn that "'main' attribute cannot be used in a module that contains top-level code". The editor doesn't know about `-parse-as-library`, so you can ignore this. The build is fine.

## The example

```sh
./build.sh
open Scribble.app
```

Scribble is a tiny image markup tool, a bit like Skitch. Draw red arrows (with a white outline, of course) or scribble on the blank canvas, or drop an image to mark it up. Pick a color, undo with ⌘Z, and save a PNG with ⌘S.

It shows:

- Drag in from Finder with `.dropDestination(for: URL.self)`.
- Drawing with `Canvas` and a `DragGesture`. Marks are stored in image coordinates, so the window can be any size.
- Saving through `ImageRenderer`. The view that draws on screen also renders the saved file, at the original's full pixel size.
- A native toolbar, keyboard shortcuts and `NSSavePanel`, each in a few lines.

## Make your own

Ask your agent something like:

> Using App.swift and build.sh as a template, make a single-file SwiftUI app that [does X]. Rename it in build.sh, and rebuild with ./build.sh until it compiles cleanly.

## Notes

- An ad-hoc signature only works on the Mac that built the app. To share the app, sign it with a Developer ID and notarize it, or let others build it themselves.
- The app isn't sandboxed, so it can read any file you drop on it. It can also run any command-line tool with `Process`.
- `build.sh` targets macOS 14 or later. To change that, edit `MIN_OS`.
