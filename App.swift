// App.swift: a complete macOS app in one file.
//
// Example: a tiny image markup tool. Draw arrows and scribbles on a blank canvas
// or a dropped image, and save it as a PNG.
//
// Build: ./build.sh    Run: open skribl.app

import SwiftUI
import UniformTypeIdentifiers

let colors: [Color] = [.red, .orange, .yellow, .green, .blue, .black]

/// What you draw on before dropping an image: white, 1200×600 points (2400×1200 pixels).
let blankCanvas = NSImage(size: NSSize(width: 1200, height: 600), flipped: false) { rect in
    NSColor.white.setFill()
    rect.fill()
    return true
}

@main
struct SkriblApp: App {
    var body: some Scene {
        WindowGroup("skribl") {
            ContentView()
                .frame(minWidth: 600, minHeight: 400)
        }
    }
}

struct ContentView: View {
    @State private var image = blankCanvas
    @State private var name = "skribl"
    @State private var marks: [Mark] = []
    @State private var tool = Mark.Tool.arrow
    @State private var color = Color.red
    @State private var size = 1.0
    @State private var isDrawing = false

    var body: some View {
        GeometryReader { geo in
            let scale = geo.size.width / image.size.width
            MarkupCanvas(image: image, marks: marks)
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let p = CGPoint(x: drag.location.x / scale, y: drag.location.y / scale)
                        if isDrawing {
                            marks[marks.count - 1].points.append(p)
                        } else {
                            marks.append(Mark(tool: tool, color: color, size: size, points: [p]))
                            isDrawing = true
                        }
                    }
                    .onEnded { _ in isDrawing = false })
                .onHover { $0 ? NSCursor.crosshair.push() : NSCursor.pop() }
        }
        .aspectRatio(image.size, contentMode: .fit)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(20)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, let dropped = NSImage(contentsOf: url) else { return false }
            image = dropped
            name = url.deletingPathExtension().lastPathComponent
            marks = []
            return true
        }
        .toolbar {
            Picker("Tool", selection: $tool) {
                Label("Arrow", systemImage: "arrow.up.right").tag(Mark.Tool.arrow)
                Label("Pen", systemImage: "scribble").tag(Mark.Tool.pen)
            }
            .pickerStyle(.segmented)

            HStack {
                ForEach(colors, id: \.self) { c in
                    Circle().fill(c)
                        .frame(width: 18, height: 18)
                        .padding(3)
                        .overlay(Circle().stroke(.primary, lineWidth: c == color ? 2 : 0))
                        .onTapGesture { color = c }
                }
            }
            .padding(.horizontal, 8)

            Slider(value: $size, in: 0.5...3)
                .frame(width: 100)
                .padding(.horizontal, 8)
                .help("Line width")

            Button("New", systemImage: "plus.square") {
                image = blankCanvas
                name = "skribl"
                marks = []
            }
            .help("New blank canvas")

            Button("Undo", systemImage: "arrow.uturn.backward") { marks.removeLast() }
                .keyboardShortcut("z")
                .disabled(marks.isEmpty)

            Button("Save", systemImage: "square.and.arrow.down", action: save)
                .keyboardShortcut("s")
        }
    }

    func save() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        panel.nameFieldStringValue = "\(name)-marked.png"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? renderPNG(image: image, marks: marks)?.write(to: url)
    }
}

// MARK: - Drawing

/// One arrow or pen stroke, in the image's own coordinates.
struct Mark {
    enum Tool { case arrow, pen }
    var tool: Tool
    var color: Color
    var size: CGFloat
    var points: [CGPoint]

    /// `s` is the base line width; everything scales with it.
    func draw(in ctx: GraphicsContext, s: CGFloat) {
        switch tool {
        case .pen:
            var path = Path()
            path.addLines(points)
            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: s * 2, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: s, lineCap: .round, lineJoin: .round))
        case .arrow:
            let (a, b) = (points.first!, points.last!)
            // Short arrows get thinner, so they keep their shape (like Skitch).
            let s = min(s, hypot(b.x - a.x, b.y - a.y) / 20)
            let path = arrow(from: a, to: b, s: s)
            ctx.stroke(path, with: .color(.white), style: StrokeStyle(lineWidth: s, lineJoin: .round))
            ctx.fill(path, with: .color(color))
        }
    }
}

/// A Skitch-style arrow: round tail, a stem that flares out in a curve,
/// and a head with swept-back barbs.
func arrow(from a: CGPoint, to b: CGPoint, s: CGFloat) -> Path {
    let length = hypot(b.x - a.x, b.y - a.y)
    guard length > 0 else { return Path() }
    let (dx, dy) = ((b.x - a.x) / length, (b.y - a.y) / length)
    // A point `along` the arrow and `across` it, measured from the tail.
    func pt(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
        CGPoint(x: a.x + dx * along - dy * across, y: a.y + dy * along + dx * across)
    }
    let tail = s * 0.5, neck = s * 1.4, barb = s * 3.5
    let headStart = length - s * 6
    var path = Path()
    let angle = atan2(dy, dx)
    path.addArc(center: a, radius: tail, startAngle: .radians(angle - .pi / 2),
                endAngle: .radians(angle + .pi / 2), clockwise: true)
    path.addQuadCurve(to: pt(headStart, neck), control: pt(headStart * 0.7, tail))
    path.addLine(to: pt(headStart - s, barb))
    path.addLine(to: pt(length, 0))
    path.addLine(to: pt(headStart - s, -barb))
    path.addLine(to: pt(headStart, -neck))
    path.addQuadCurve(to: pt(0, -tail), control: pt(headStart * 0.7, -tail))
    path.closeSubpath()
    return path
}

/// Draws the image with its marks. Used on screen and for saving.
struct MarkupCanvas: View {
    let image: NSImage
    let marks: [Mark]

    var body: some View {
        Canvas { ctx, size in
            ctx.draw(Image(nsImage: image), in: CGRect(origin: .zero, size: size))
            ctx.scaleBy(x: size.width / image.size.width, y: size.height / image.size.height)
            ctx.addFilter(.shadow(color: .black.opacity(0.4), radius: 3))
            let s = max(image.size.width, image.size.height) / 150
            ctx.drawLayer { layer in
                for mark in marks { mark.draw(in: layer, s: s * mark.size) }
            }
        }
    }
}

/// Renders the marked-up image at the original's full pixel size.
@MainActor
func renderPNG(image: NSImage, marks: [Mark]) -> Data? {
    let renderer = ImageRenderer(content: MarkupCanvas(image: image, marks: marks)
        .frame(width: image.size.width, height: image.size.height))
    // Images drawn in code (like the blank canvas) report 0 pixels: save those at 2x.
    let pixels = image.representations.first?.pixelsWide ?? 0
    renderer.scale = pixels > 0 ? CGFloat(pixels) / image.size.width : 2
    guard let cg = renderer.cgImage else { return nil }
    return NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
}
