import SwiftUI
import AppKit

@main
struct SecondScreenApp: App {
    @StateObject private var viewModel = AppViewModel()
    var body: some Scene {
        MenuBarExtra {
            MenuBarView(viewModel: viewModel)
        } label: {
            AnimatedStatusIcon(mode: viewModel.currentMode)
        }
        .menuBarExtraStyle(.window)
    }
}

private enum StatusIcons {
    static let laptop = make(isLaptop: true)
    static let display = make(isLaptop: false)

    private static func make(isLaptop: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { _ in
            NSColor.black.setStroke()
            let screen = NSBezierPath(roundedRect: NSRect(x: 3.5, y: 5, width: 15, height: 11), xRadius: 1.4, yRadius: 1.4)
            screen.lineWidth = 1.4
            screen.lineJoinStyle = .round
            if isLaptop {
                NSColor.black.setFill()
                screen.fill()
            } else {
                screen.stroke()
            }
            let base = NSBezierPath()
            base.lineWidth = 1.4
            base.lineCapStyle = .round
            if isLaptop {
                base.move(to: NSPoint(x: 2, y: 3))
                base.line(to: NSPoint(x: 20, y: 3))
            } else {
                base.move(to: NSPoint(x: 11, y: 5))
                base.line(to: NSPoint(x: 11, y: 3))
                base.move(to: NSPoint(x: 7, y: 3))
                base.line(to: NSPoint(x: 15, y: 3))
            }
            base.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }
}

private struct AnimatedStatusIcon: View {
    let mode: DisplayMode?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var displayed: NSImage = StatusIcons.display
    @State private var lastMode: DisplayMode?
    @State private var animationID = UUID()

    var body: some View {
        Label { Text("SecondScreen") } icon: { Image(nsImage: displayed) }
            .labelStyle(.iconOnly)
            .onAppear {
                displayed = icon(for: mode)
                lastMode = mode
            }
            .onChange(of: mode) { next in
                let destination = icon(for: next)
                guard let previous = lastMode, let next = next, previous != next, !reduceMotion else {
                    animationID = UUID()
                    displayed = destination
                    lastMode = next
                    return
                }
                let source = icon(for: previous)
                let id = UUID()
                animationID = id
                lastMode = next
                for frame in 1...12 {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Double(frame) * 0.025) {
                        guard animationID == id else { return }
                        displayed = frame == 12 ? destination : StatusIcons.crossfadeFrame(from: source, to: destination, frame: frame)
                    }
                }
            }
    }
    private func icon(for mode: DisplayMode?) -> NSImage {
        mode == .laptop ? StatusIcons.laptop : StatusIcons.display
    }
}

private extension StatusIcons {
    static func crossfadeFrame(from: NSImage, to: NSImage, frame: Int) -> NSImage {
        let image = NSImage(size: NSSize(width: 22, height: 18), flipped: false) { rect in
            let progress = CGFloat(frame) / 12
            from.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1 - progress)
            to.draw(in: rect, from: .zero, operation: .sourceOver, fraction: progress)
            return true
        }
        image.isTemplate = true
        return image
    }
}
