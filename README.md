# Single-file macOS apps

Native SwiftUI apps in one file, without an Xcode project. Nice to quickly build a small throwaway app, like a better bash script. Works well with coding agents, one file is easy to read and change. 

## How?

1. **Write one Swift file with `@main`.** Put it on your `App` struct, with your SwiftUI views below it in the same file.
2. **Compile it.** `-parse-as-library` lets `@main` work in a single file:
   ```sh
   xcrun swiftc -O -parse-as-library -target arm64-apple-macos14.0 App.swift -o MyApp
   ```
3. **Make a bundle.** An `.app` is just a folder. Put the binary in `MyApp.app/Contents/MacOS/MyApp`.
4. **Add `MyApp.app/Contents/Info.plist`.** These are the keys you need:
   ```xml
   <key>CFBundleExecutable</key><string>MyApp</string>
   <key>CFBundleIdentifier</key><string>com.example.MyApp</string>
   <key>CFBundlePackageType</key><string>APPL</string>
   <key>NSPrincipalClass</key><string>NSApplication</string>
   ```
5. **Sign it ad hoc** so macOS will run it on this Mac: `codesign --force --sign - MyApp.app`

Done. [`build.sh`](build.sh) does all five steps. Set `APP` and `BUNDLE_ID` at the top, then run it.

Your editor may warn that "'main' attribute cannot be used in a module that contains top-level code". The editor doesn't know about `-parse-as-library`, so you can ignore this. The build is fine.

## The example

<img width="1012" height="564" alt="Bildschirmfoto 2026-12-11 um 17 16 38" src="https://github.com/user-attachments/assets/a39e411d-8744-4333-b1cb-77bad36c53e8" />


```sh
./build.sh
open skribl.app
```

skribl is a tiny image markup tool, like 10% of Skitch, in 198 lines of Swift. Draw arrows and lines, in colors and drag in an image to scribble upon.

It shows:

- Drag in from Finder with `.dropDestination(for: URL.self)`.
- Drawing with `Canvas` and a `DragGesture`. Marks are stored in image coordinates, so the window can be any size.
- Saving through `ImageRenderer`. The view that draws on screen also renders the saved file, at the original's full pixel size.
- A native toolbar, keyboard shortcuts and `NSSavePanel`, each in a few lines.

## Make your own

Ask your friendly agent something like:

> Using App.swift and build.sh as a template, make a single-file SwiftUI app that [does X]. Rename it in build.sh, and rebuild with ./build.sh until it compiles cleanly.

## Notes

- An ad-hoc signature only works on the Mac that built the app. To share the app, sign it with a Developer ID and notarize it, or let others build it themselves.
- The app isn't sandboxed, so it can read any file you drop on it. It can also run any command-line tool with `Process`.
- `build.sh` targets macOS 14 or later. To change that, edit `MIN_OS`.
