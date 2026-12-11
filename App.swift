// App.swift: a complete macOS app in one file.
//
// Example: drop an image, pick a size and format, and the app runs macOS's
// built-in `sips` tool to convert it. Drag the result out to Finder.
// Most small tools are this shape: a native window around a command-line tool.
//
// Build: ./build.sh    Run: open Resize.app

import SwiftUI
import UniformTypeIdentifiers

// Everything you might want to tweak lives here.
enum Config {
    static let title = "Resize"
    static let tool = "/usr/bin/sips"
    static let sizes = [512, 1024, 2048]

    /// Results go to an `output/` folder next to the .app.
    static var outputDir: URL {
        Bundle.main.bundleURL
            .deletingLastPathComponent()
            .appendingPathComponent("output", isDirectory: true)
    }
}

enum Format: String, CaseIterable, Identifiable {
    case jpeg, png, heic
    var id: Self { self }
}

@main
struct ResizeApp: App {
    var body: some Scene {
        WindowGroup(Config.title) {
            ContentView()
                .frame(minWidth: 720, minHeight: 440)
        }
    }
}

struct ContentView: View {
    @State private var input: URL?
    @State private var output: URL?
    @State private var maxSide = 1024
    @State private var format = Format.jpeg
    @State private var isRunning = false
    @State private var status = "Drop an image on the left."

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 20) {
                DropZone(url: $input)
                ResultView(url: output, isRunning: isRunning)
            }

            HStack(spacing: 20) {
                Picker("Longest side", selection: $maxSide) {
                    ForEach(Config.sizes, id: \.self) { Text(verbatim: "\($0) px").tag($0) }
                }
                .fixedSize()

                Picker("Format", selection: $format) {
                    ForEach(Format.allCases) { Text($0.rawValue.uppercased()).tag($0) }
                }
                .pickerStyle(.segmented)
                .fixedSize()

                Spacer()

                Button(isRunning ? "Converting…" : "Convert", action: convert)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(input == nil || isRunning)
            }

            Text(status)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(3)
                .textSelection(.enabled)
        }
        .padding(20)
    }

    func convert() {
        guard let input else { return }
        let dir = Config.outputDir
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let out = uniqueURL(in: dir,
                            stem: input.deletingPathExtension().lastPathComponent,
                            ext: format.rawValue)

        isRunning = true
        output = nil
        status = "Converting…"

        Task {
            let result = await run(Config.tool, [
                "-Z", "\(maxSide)",
                "-s", "format", format.rawValue,
                input.path, "--out", out.path,
            ])
            isRunning = false
            if result.status == 0 {
                output = out
                status = "Saved \(out.path). Drag the result anywhere to copy it."
            } else {
                status = "Failed (exit \(result.status)): \(result.log)"
            }
        }
    }
}

// MARK: - Views

/// Accepts a file dropped from Finder.
struct DropZone: View {
    @Binding var url: URL?
    @State private var isTargeted = false

    var body: some View {
        Pane(highlighted: isTargeted) {
            if let url, let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit().padding(10)
            } else {
                Label("Drop an image", systemImage: "photo.on.rectangle.angled")
                    .foregroundStyle(.secondary)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            guard let first = urls.first else { return false }
            url = first
            return true
        } isTargeted: { isTargeted = $0 }
    }
}

/// Shows the result and lets you drag it out as a real file.
struct ResultView: View {
    let url: URL?
    let isRunning: Bool

    var body: some View {
        Pane {
            if let url, let image = NSImage(contentsOf: url) {
                Image(nsImage: image).resizable().scaledToFit().padding(10)
                    .onDrag { fileProvider(for: url) }
            } else if isRunning {
                ProgressView()
            } else {
                Text("No result yet").foregroundStyle(.secondary)
            }
        }
    }
}

/// A rounded box both sides share.
struct Pane<Content: View>: View {
    var highlighted = false
    @ViewBuilder var content: Content

    var body: some View {
        ZStack { content }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.quaternary.opacity(highlighted ? 1 : 0.4),
                        in: RoundedRectangle(cornerRadius: 12))
    }
}

// MARK: - Helpers

/// Runs a command-line tool off the main thread. Returns its exit code and output.
func run(_ tool: String, _ args: [String]) async -> (status: Int32, log: String) {
    await Task.detached {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, error.localizedDescription) }
        // Read before waiting: a tool that fills the pipe would otherwise block forever.
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }.value
}

/// Drag payload that Finder copies as a file.
/// `suggestedName` has no extension: the receiver adds it from the type (else `foo.png.png`).
func fileProvider(for url: URL) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.suggestedName = url.deletingPathExtension().lastPathComponent
    let type = UTType(filenameExtension: url.pathExtension) ?? .data
    provider.registerFileRepresentation(forTypeIdentifier: type.identifier,
                                        fileOptions: [], visibility: .all) { done in
        done(url, false, nil)
        return nil
    }
    return provider
}

/// `dir/stem.ext`, or `stem-2.ext`, `stem-3.ext`, … if that already exists.
func uniqueURL(in dir: URL, stem: String, ext: String) -> URL {
    var url = dir.appendingPathComponent("\(stem).\(ext)")
    var n = 2
    while FileManager.default.fileExists(atPath: url.path) {
        url = dir.appendingPathComponent("\(stem)-\(n).\(ext)")
        n += 1
    }
    return url
}
