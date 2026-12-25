import AppKit
import StreamProtocol

/// A device's files dropped into the app under the point its person let go at, as a drag on the Mac itself (this fork;
/// docs/files-plan.md §7.4 is the plan). A small panel of Sill's own beside the point starts a dragging session of the
/// files; Sill's mouse events press it, carry the drag to the point and let go there. Where nothing takes them, they stay
/// where they were saved. Main actor; one at a time.
@MainActor
final class FileDrop {
    /// Why files were saved and not dropped, on the wire (`FileTransfer.dropRefused`): a word, never a sentence.
    enum Refusal: String { case notTaken, systemUI, nothingStreams, buttonHeld, noAccessibility, busy, dryRun }
    enum Outcome: Equatable { case into(String), refused(Refusal) }

    private(set) var running = false

    /// A window of the list macOS gives, front to back.
    struct Window { var owner: String, pid: pid_t, layer: Int, alpha: Double, frame: CGRect }

    /// The owner of the window under `point` (top-left global) that would take a drop, or nil over the Dock, the menu bar
    /// and the rest of the system's own. `screen`, `visible`: the point's screen, and without its menu bar and Dock.
    nonisolated static func target(at point: CGPoint, in windows: [Window], screen: CGRect, visible: CGRect, own: pid_t) -> Window? {
        for w in windows where w.frame.contains(point) && w.alpha > 0 && w.pid != own {
            // Both keep windows as large as the screen that take nothing; the Dock's bar itself is outside `visible`.
            if w.owner == "Dock" || w.owner == "Window Server" { continue }
            // Finder's desktop is far below every window; a floating window of an app is an ordinary target.
            let takes = w.layer < 0 ? w.owner == "Finder" : w.layer == 0 || w.layer == Int(CGWindowLevelForKey(.floatingWindow))
            guard takes, visible.contains(point) || (w.layer == 0 && w.frame.contains(screen)) else { return nil }
            return w
        }
        return nil
    }

    private static func windows() -> [Window] {
        (CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { w in
            guard let b = w[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: b as CFDictionary),
                  let pid = w[kCGWindowOwnerPID as String] as? pid_t else { return nil }
            return Window(owner: w[kCGWindowOwnerName as String] as? String ?? "", pid: pid, layer: w[kCGWindowLayer as String] as? Int ?? 0,
                          alpha: w[kCGWindowAlpha as String] as? Double ?? 1, frame: frame)
        }
    }

    /// `post`: one of Sill's mouse events there (InputInjector.dropPointer).
    func drop(_ urls: [URL], at point: CGPoint, post: @escaping (PointerAction, CGPoint) -> Void) async -> Outcome {
        guard !running else { return .refused(.busy) }
        guard let primary = NSScreen.screens.first, let screen = NSScreen.screens.first(where: { Self.topLeft($0.frame, primary).contains(point) })
        else { return .refused(.nothingStreams) }
        let area = Self.topLeft(screen.frame, primary)
        guard let under = Self.target(at: point, in: Self.windows(), screen: area, visible: Self.topLeft(screen.visibleFrame, primary), own: getpid())
        else { return .refused(.systemUI) }
        running = true
        defer { running = false }
        // Beside the point, towards the middle of the screen: over it the panel would be what the drag lands on.
        let start = CGPoint(x: point.x + (point.x < area.midX ? 60 : -60), y: point.y + (point.y < area.midY ? 60 : -60))
        let side: CGFloat = 16
        let panel = NSPanel(contentRect: CGRect(x: start.x - side / 2, y: primary.frame.maxY - start.y - side / 2, width: side, height: side),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let view = DragView(urls)
        panel.contentView = view
        panel.isReleasedWhenClosed = false
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.hasShadow = false
        panel.backgroundColor = NSColor(white: 0.5, alpha: 0.05)   // wholly clear, a click would go through it
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        panel.orderFrontRegardless()
        defer { panel.close() }
        func pause(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }
        await pause(60)
        post(.move, start)
        await pause(40)
        post(.leftDown, start)
        for _ in 0..<20 where !view.pressed { await pause(10) }
        // The way there in steps: a target opens itself to a drag that comes in, moves and rests.
        for step in 1...8 {
            let k = CGFloat(step) / 8
            post(.move, CGPoint(x: start.x + (point.x - start.x) * k, y: start.y + (point.y - start.y) * k))
            await pause(20)
        }
        for nudge in [1.0, 0.0] {
            await pause(80)
            post(.move, CGPoint(x: point.x + nudge, y: point.y))
        }
        await pause(120)
        post(.leftUp, point)
        for _ in 0..<150 where view.began && view.ended == nil { await pause(20) }
        guard let operation = view.ended, !operation.isEmpty else { return .refused(.notTaken) }
        return .into(NSRunningApplication(processIdentifier: under.pid)?.localizedName ?? under.owner)
    }

    /// AppKit's rectangle in top-left global points.
    private static func topLeft(_ r: CGRect, _ primary: NSScreen) -> CGRect {
        CGRect(x: r.minX, y: primary.frame.maxY - r.maxY, width: r.width, height: r.height)
    }

    private final class DragView: NSView, NSDraggingSource {
        private let urls: [URL]
        private(set) var pressed = false, began = false
        private(set) var ended: NSDragOperation?
        init(_ urls: [URL]) { self.urls = urls; super.init(frame: CGRect(x: 0, y: 0, width: 16, height: 16)) }
        required init?(coder: NSCoder) { fatalError() }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            pressed = true
            let items = urls.enumerated().map { n, url in
                let item = NSDraggingItem(pasteboardWriter: url as NSURL)
                item.setDraggingFrame(CGRect(x: CGFloat(n) * 2, y: CGFloat(n) * -2, width: 32, height: 32), contents: NSWorkspace.shared.icon(forFile: url.path))
                return item
            }
            beginDraggingSession(with: items, event: event, source: self).animatesToStartingPositionsOnCancelOrFail = false
            began = true
        }
        // No `.link`: Finder would make an alias to a file that may go.
        func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { [.copy, .move, .generic] }
        func draggingSession(_ session: NSDraggingSession, endedAt point: NSPoint, operation: NSDragOperation) { ended = operation }
        func ignoreModifierKeys(for session: NSDraggingSession) -> Bool { true }
    }
}
