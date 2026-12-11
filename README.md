# Single-file macOS app

A native SwiftUI app in one Swift file, built with a 40-line shell script. You don't need an Xcode project or any dependencies, just the Command Line Tools (`xcode-select --install`).

It works well for wrapping a shell script or a CLI tool in a small drag-and-drop window. It also works well with coding agents like Claude Code: one file is easy to read and to change.

## Try it

```sh
./build.sh
open Resize.app
```

The example app is a small image resizer around macOS's built-in `sips` tool. Drop an image, pick a size and format, then convert. Results go to `output/` next to the app. Drag a result out to copy it.

## Make your own

Ask your agent something like:

> Using App.swift and build.sh as a template, make a single-file SwiftUI app that [does X]. Rename it in build.sh, and rebuild with ./build.sh until it compiles cleanly.

Or edit `App.swift` yourself, set `APP` and `BUNDLE_ID` in `build.sh`, and rerun it.

## What the example shows

- `@main` in a single file. `-parse-as-library` makes this work. Your editor may still warn that "'main' attribute cannot be used…": ignore it, the build is fine.
- Drag in from Finder with `.dropDestination(for: URL.self)`.
- Running a CLI tool with `Process` off the main thread. The example reads the pipe before waiting, so tools with a lot of output don't hang.
- Drag out to Finder as a real file. `suggestedName` has no extension, or you get `foo.png.png`.
- Output saved next to the `.app` (`Bundle.main.bundleURL`), with `-2`, `-3` added instead of overwriting.

## Notes

- `build.sh` signs the app ad hoc. That's enough to run it on the Mac that built it. To share it, sign with a Developer ID and notarize, or let others build it themselves.
- The app isn't sandboxed, so it can run any tool and read any file you drop on it.
- It needs macOS 14 or later. To change that, edit `MIN_OS` in `build.sh`.
